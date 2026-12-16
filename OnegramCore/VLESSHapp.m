#import "VLESSHapp.h"
#import "VLESSEncoding.h"
#import "VLESSHappKeys.h"
#import "monocypher.h"
#include <openssl/bio.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/pem.h>
#include <openssl/rsa.h>
#include <openssl/crypto.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static const char * const kVLHappPrefixes[5] = {
    "crypt/", "crypt2/", "crypt3/", "crypt4/", "crypt5/"
};

static int VLHappEnvelopeGeneration(const char *text, const char **payload) {
    if (!text) return 0;
    for (int i = 0; i < 5; i++) {
        size_t length = strlen(kVLHappPrefixes[i]);
        if (strncmp(text, kVLHappPrefixes[i], length) == 0) {
            if (payload) *payload = text + length;
            return i + 1;
        }
    }
    return 0;
}

static EVP_PKEY *VLHappLoadKey(const char *base64, int pkcs8) {
    if (!base64) return NULL;
    const char *label = pkcs8 ? "PRIVATE KEY" : "RSA PRIVATE KEY";
    size_t textLength = strlen(base64);
    size_t capacity = textLength + (textLength / 64) + 128;
    char *pem = malloc(capacity);
    if (!pem) return NULL;
    size_t used = (size_t)snprintf(pem, capacity, "-----BEGIN %s-----\n", label);
    for (size_t offset = 0; offset < textLength && used + 66 < capacity; offset += 64) {
        size_t chunk = textLength - offset > 64 ? 64 : textLength - offset;
        memcpy(pem + used, base64 + offset, chunk);
        used += chunk;
        pem[used++] = '\n';
    }
    used += (size_t)snprintf(pem + used, capacity - used, "-----END %s-----\n", label);
    BIO *bio = BIO_new_mem_buf(pem, (int)used);
    EVP_PKEY *key = NULL;
    if (bio) {
        if (pkcs8) {
            key = PEM_read_bio_PrivateKey(bio, NULL, NULL, NULL);
        } else {
            RSA *rsa = PEM_read_bio_RSAPrivateKey(bio, NULL, NULL, NULL);
            if (rsa) {
                key = EVP_PKEY_new();
                if (key) EVP_PKEY_assign_RSA(key, rsa);
                else RSA_free(rsa);
            }
        }
        BIO_free(bio);
    }
    OPENSSL_cleanse(pem, capacity);
    free(pem);
    ERR_clear_error();
    return key;
}

static uint8_t *VLHappDecodeBase64(const void *text, size_t length, size_t *written) {
    if (!text || length == 0 || length > 1048576) return NULL;
    uint8_t *decoded = malloc(length);
    if (!decoded) return NULL;
    size_t count = 0;
    if (!VLDecodeBase64Bytes((const char *)text, length, decoded, length, &count)) {
        free(decoded);
        return NULL;
    }
    *written = count;
    return decoded;
}

static uint8_t *VLHappRSADecrypt(EVP_PKEY *key, const uint8_t *ciphertext, size_t length, size_t *plainLength) {
    if (!key || !ciphertext || length == 0) return NULL;
    RSA *rsa = EVP_PKEY_get1_RSA(key);
    if (!rsa) return NULL;
    int blockSize = RSA_size(rsa);
    if (blockSize <= 0 || length % (size_t)blockSize != 0) {
        RSA_free(rsa);
        return NULL;
    }
    uint8_t *plain = malloc(length + 1);
    if (!plain) {
        RSA_free(rsa);
        return NULL;
    }
    size_t total = 0;
    for (size_t offset = 0; offset < length; offset += (size_t)blockSize) {
        int count = RSA_private_decrypt(blockSize, ciphertext + offset, plain + total, rsa, RSA_PKCS1_PADDING);
        if (count < 0) {
            OPENSSL_cleanse(plain, length + 1);
            free(plain);
            RSA_free(rsa);
            ERR_clear_error();
            return NULL;
        }
        total += (size_t)count;
    }
    plain[total] = 0;
    RSA_free(rsa);
    ERR_clear_error();
    if (plainLength) *plainLength = total;
    return plain;
}

static void VLHappSwapPairs(uint8_t *bytes, size_t length) {
    for (size_t i = 0; i + 1 < length; i += 2) {
        uint8_t value = bytes[i];
        bytes[i] = bytes[i + 1];
        bytes[i + 1] = value;
    }
}

static void VLHappSwapBlockHalves(uint8_t *bytes, size_t length) {
    size_t aligned = length - (length % 4);
    for (size_t i = 0; i < aligned; i += 4) {
        uint8_t first = bytes[i];
        uint8_t second = bytes[i + 1];
        bytes[i] = bytes[i + 2];
        bytes[i + 1] = bytes[i + 3];
        bytes[i + 2] = first;
        bytes[i + 3] = second;
    }
}

static char *VLHappCrypt5Body(const uint8_t *body, size_t bodyLength, EVP_PKEY *key, int salted) {
    size_t lengthStart = 12;
    const uint8_t *salt = NULL;
    if (bodyLength < 13) return NULL;
    if (salted) {
        if (bodyLength < 22) return NULL;
        salt = body + 14;
        lengthStart = 22;
    }
    const uint8_t *nonce = body;
    size_t lengthEnd = lengthStart;
    size_t segmentLength = 0;
    while (lengthEnd < bodyLength && body[lengthEnd] >= '0' && body[lengthEnd] <= '9') {
        if (segmentLength > 100000) return NULL;
        segmentLength = segmentLength * 10 + (size_t)(body[lengthEnd] - '0');
        lengthEnd++;
    }
    if (lengthEnd == lengthStart || lengthEnd >= bodyLength) return NULL;
    const uint8_t *packed = body + lengthEnd;
    size_t packedLength = bodyLength - lengthEnd;
    if (packedLength == 0 || segmentLength > packedLength - 1) return NULL;

    size_t cipherTextLength = 0;
    uint8_t *encryptedURL = VLHappDecodeBase64(packed + 1, segmentLength, &cipherTextLength);
    if (!encryptedURL) return NULL;

    size_t rsaCipherLength = 0;
    const uint8_t *rsaCipherText = packed + 1 + segmentLength;
    size_t rsaCipherTextLength = packedLength - 1 - segmentLength;
    uint8_t *rsaCipher = VLHappDecodeBase64(rsaCipherText, rsaCipherTextLength, &rsaCipherLength);
    if (!rsaCipher) { free(encryptedURL); return NULL; }

    size_t rsaPlainLength = 0;
    uint8_t *rsaPlain = VLHappRSADecrypt(key, rsaCipher, rsaCipherLength, &rsaPlainLength);
    OPENSSL_cleanse(rsaCipher, rsaCipherLength);
    free(rsaCipher);
    if (!rsaPlain) { free(encryptedURL); return NULL; }
    VLHappSwapPairs(rsaPlain, rsaPlainLength);
    size_t chachaKeyLength = 0;
    uint8_t *chachaKey = VLHappDecodeBase64(rsaPlain, rsaPlainLength, &chachaKeyLength);
    OPENSSL_cleanse(rsaPlain, rsaPlainLength);
    free(rsaPlain);
    if (!chachaKey || chachaKeyLength != 32) {
        if (chachaKey) { OPENSSL_cleanse(chachaKey, chachaKeyLength); free(chachaKey); }
        free(encryptedURL);
        return NULL;
    }
    if (salt) {
        for (size_t i = 0; i < 32; i++) chachaKey[i] ^= salt[i % 8];
    }

    size_t ciphertextLength = 0;
    uint8_t *ciphertext = VLHappDecodeBase64(encryptedURL, cipherTextLength, &ciphertextLength);
    free(encryptedURL);
    if (!ciphertext || ciphertextLength < 16) {
        if (ciphertext) { OPENSSL_cleanse(ciphertext, ciphertextLength); free(ciphertext); }
        OPENSSL_cleanse(chachaKey, 32);
        free(chachaKey);
        return NULL;
    }
    size_t encryptedLength = ciphertextLength - 16;
    uint8_t *intermediate = malloc(encryptedLength + 1);
    char *result = NULL;
    if (intermediate) {
        crypto_aead_ctx context;
        crypto_aead_init_ietf(&context, chachaKey, nonce);
        if (crypto_aead_read(&context, intermediate, ciphertext + encryptedLength,
                             NULL, 0, ciphertext, encryptedLength) == 0) {
            VLHappSwapPairs(intermediate, encryptedLength);
            size_t outputLength = 0;
            uint8_t *output = VLHappDecodeBase64(intermediate, encryptedLength, &outputLength);
            if (output) {
                result = malloc(outputLength + 1);
                if (result) {
                    memcpy(result, output, outputLength);
                    result[outputLength] = 0;
                }
                OPENSSL_cleanse(output, outputLength);
                free(output);
            }
        }
    }
    if (intermediate) { OPENSSL_cleanse(intermediate, encryptedLength + 1); free(intermediate); }
    OPENSSL_cleanse(ciphertext, ciphertextLength);
    free(ciphertext);
    OPENSSL_cleanse(chachaKey, 32);
    free(chachaKey);
    return result;
}

static char *VLHappOpenEnvelope(int generation, const char *payload) {
    if (!payload || payload[0] == 0) return NULL;
    size_t payloadLength = strlen(payload);
    if (payloadLength > 1048576) return NULL;
    if (generation >= 1 && generation <= 4) {
        size_t decodedLength = 0;
        uint8_t *decoded = VLHappDecodeBase64(payload, payloadLength, &decodedLength);
        if (!decoded) return NULL;
        EVP_PKEY *key = VLHappLoadKey(kVLHappLegacyKeys[generation - 1], 0);
        if (!key) { free(decoded); return NULL; }
        size_t plainLength = 0;
        uint8_t *plain = VLHappRSADecrypt(key, decoded, decodedLength, &plainLength);
        EVP_PKEY_free(key);
        OPENSSL_cleanse(decoded, decodedLength);
        free(decoded);
        if (!plain) return NULL;
        return (char *)plain;
    }
    if (generation != 5) return NULL;
    uint8_t *buffer = malloc(payloadLength + 1);
    if (!buffer) return NULL;
    memcpy(buffer, payload, payloadLength);
    buffer[payloadLength] = 0;
    VLHappSwapBlockHalves(buffer, payloadLength);
    if (payloadLength < 8) { free(buffer); return NULL; }
    char marker[9];
    memcpy(marker, buffer, 4);
    memcpy(marker + 4, buffer + payloadLength - 4, 4);
    marker[8] = 0;
    int keyIndex = -1;
    for (int i = 0; i < 36; i++) {
        if (strcmp(marker, kVLHappCrypt5Markers[i]) == 0) { keyIndex = i; break; }
    }
    if (keyIndex < 0) { free(buffer); return NULL; }
    EVP_PKEY *key = VLHappLoadKey(kVLHappCrypt5Keys[keyIndex], 1);
    if (!key) { free(buffer); return NULL; }
    const uint8_t *body = buffer + 4;
    size_t bodyLength = payloadLength - 8;
    int preferSalted = bodyLength > 12 && !(body[12] >= '0' && body[12] <= '9');
    char *result = VLHappCrypt5Body(body, bodyLength, key, preferSalted);
    if (!result) result = VLHappCrypt5Body(body, bodyLength, key, !preferSalted);
    EVP_PKEY_free(key);
    free(buffer);
    ERR_clear_error();
    return result;
}

@implementation VLESSHapp

+ (BOOL)isLink:(id)link {
    if (![link isKindOfClass:[NSString class]]) return NO;
    NSCharacterSet *whitespace = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *trimmed = [link stringByTrimmingCharactersInSet:whitespace];
    if (trimmed.length <= [@"happ://" length]) return NO;
    if ([trimmed rangeOfString:@"happ://" options:NSCaseInsensitiveSearch | NSAnchoredSearch].location != 0) return NO;
    return [trimmed rangeOfCharacterFromSet:whitespace].location == NSNotFound;
}

+ (NSString *)openedPath:(NSString *)path {
    if (![path isKindOfClass:[NSString class]]) return nil;
    const char *utf8 = [path UTF8String];
    const char *payload = NULL;
    int generation = utf8 ? VLHappEnvelopeGeneration(utf8, &payload) : 0;
    if (generation != 0) {
        NSString *encoded = [NSString stringWithUTF8String:payload];
        NSString *unescaped = [encoded stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
        if (unescaped) encoded = unescaped;
        const char *cipher = [encoded UTF8String];
        char *plain = cipher ? VLHappOpenEnvelope(generation, cipher) : NULL;
        NSString *result = plain ? [NSString stringWithUTF8String:plain] : nil;
        if (plain) {
            OPENSSL_cleanse(plain, strlen(plain));
            free(plain);
        }
        return result;
    }
    NSString *decoded = [path stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    if (decoded) path = decoded;
    if (!path) return nil;
    if ([path rangeOfString:@"://"].location != NSNotFound) return path;
    NSData *ascii = [path dataUsingEncoding:NSASCIIStringEncoding allowLossyConversion:NO];
    if (ascii.length == 0) return nil;
    NSMutableData *data = [NSMutableData dataWithLength:ascii.length];
    size_t written = 0;
    if (!VLDecodeBase64Bytes(ascii.bytes, ascii.length, data.mutableBytes, data.length, &written)) return nil;
    if (written == 0) return nil;
    [data setLength:written];
    return [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease];
}

+ (int)resolveLink:(NSString *)link text:(NSString **)text {
    NSString *trimmed = nil;
    if ([link isKindOfClass:[NSString class]]) {
        trimmed = [link stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    unsigned int attempts = 0;
    while (1) {
        if (![self isLink:trimmed]) break;
        NSString *path = [trimmed substringFromIndex:[@"happ://" length]];
        if (!path) goto routing;
        if ([path rangeOfString:@"routing/" options:NSCaseInsensitiveSearch | NSAnchoredSearch].location == 0) goto routing;
        if ([path rangeOfString:@"add/" options:NSCaseInsensitiveSearch | NSAnchoredSearch].location == 0) {
            path = [path substringFromIndex:4];
        }
        NSString *opened = [self openedPath:path];
        trimmed = [opened stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        attempts++;
        if (attempts >= 3) break;
    }
    if (trimmed.length != 0 && ![self isLink:trimmed]) {
        if (text) *text = trimmed;
        NSString *lower = [trimmed lowercaseString];
        if ([lower hasPrefix:@"https://"] || [lower hasPrefix:@"http://"]) {
            if ([trimmed rangeOfCharacterFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].location == NSNotFound) return 1;
            return 2;
        }
    }
    return 0;
routing:
    if (text) *text = trimmed;
    return 3;
}

+ (NSString *)userAgent {
    return @"Happ/3.7.0";
}

+ (NSDictionary *)profileFieldsInText:(NSString *)text {
    NSMutableDictionary *fields = [NSMutableDictionary dictionary];
    NSArray *allowed = [NSArray arrayWithObjects:@"profile-title", @"profile-update-interval",
                        @"subscription-userinfo", @"support-url", @"profile-web-page-url", @"announce", nil];
    for (NSString *raw in [text componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *line = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (![line hasPrefix:@"#"]) continue;
        NSRange colon = [line rangeOfString:@":"];
        if (colon.location == NSNotFound || colon.location < 2) continue;
        NSString *key = [[[line substringWithRange:NSMakeRange(1, colon.location - 1)]
                          stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
        NSString *value = [[line substringFromIndex:colon.location + 1]
                           stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (value.length != 0 && [allowed containsObject:key] && [fields objectForKey:key] == nil) {
            [fields setObject:value forKey:key];
        }
    }
    return fields;
}

@end
