#import "VLESSIncy.h"
#import "VLESSEncoding.h"
#import "OGCoreJSON.h"
#include <openssl/evp.h>
#include <openssl/err.h>
#include <string.h>

static const uint8_t kVLESSIncyAESKey[32] = {
    0xf6, 0xd4, 0x0e, 0xa0, 0xc8, 0xa8, 0x89, 0x9d,
    0x7c, 0x68, 0x2d, 0x09, 0xba, 0x0d, 0x41, 0x65,
    0xdf, 0xe2, 0xb3, 0xdd, 0x45, 0xe6, 0xbb, 0x3e,
    0x25, 0xcb, 0x23, 0x3c, 0xf0, 0x0c, 0x24, 0x62
};

@implementation VLESSIncy

+ (BOOL)isLink:(id)link {
    if (![link isKindOfClass:[NSString class]]) return NO;
    NSCharacterSet *whitespace = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *trimmed = [link stringByTrimmingCharactersInSet:whitespace];
    if (trimmed.length <= [@"incy://" length] || (trimmed.length >> 13) != 0) return NO;
    if ([trimmed rangeOfString:@"incy://" options:NSCaseInsensitiveSearch | NSAnchoredSearch].location != 0) return NO;
    NSMutableCharacterSet *forbidden = [[NSCharacterSet controlCharacterSet] mutableCopy];
    [forbidden formUnionWithCharacterSet:whitespace];
    BOOL valid = [trimmed rangeOfCharacterFromSet:forbidden].location == NSNotFound;
    [forbidden release];
    return valid;
}

+ (NSString *)sourceOfLink:(NSString *)link name:(NSString **)name {
    if (name) *name = nil;
    if (![self isLink:link]) return nil;
    NSString *trimmed = [link stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *rest = [trimmed substringFromIndex:[@"incy://" length]];
    NSRange slash = [rest rangeOfString:@"/"];
    if (slash.location == NSNotFound) return nil;
    NSString *scheme = [[rest substringToIndex:slash.location] lowercaseString];
    NSString *payload = [rest substringFromIndex:slash.location + 1];
    if ([scheme isEqualToString:@"crypt1"]) {
        while ([payload hasSuffix:@"/"]) payload = [payload substringToIndex:payload.length - 1];
        if (payload.length == 0) return nil;
        NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
            @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_="];
        if ([payload rangeOfCharacterFromSet:[allowed invertedSet]].location != NSNotFound) return nil;
        NSData *ascii = [payload dataUsingEncoding:NSASCIIStringEncoding];
        if (!ascii.length) return nil;
        NSMutableData *decoded = [NSMutableData dataWithLength:ascii.length];
        size_t decodedLength = 0;
        if (!VLDecodeBase64Bytes(ascii.bytes, ascii.length, decoded.mutableBytes, decoded.length, &decodedLength)) return nil;
        if (decodedLength < 29) return nil;
        const uint8_t *bytes = decoded.bytes;
        size_t cipherLength = decodedLength - 28;
        NSMutableData *plain = [NSMutableData dataWithLength:cipherLength];
        EVP_CIPHER_CTX *context = EVP_CIPHER_CTX_new();
        int outputLength = 0;
        int finalLength = 0;
        BOOL decrypted = NO;
        if (context) {
            if (EVP_DecryptInit_ex(context, EVP_aes_256_gcm(), NULL, NULL, NULL) == 1 &&
                EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) == 1 &&
                EVP_DecryptInit_ex(context, NULL, NULL, kVLESSIncyAESKey, bytes) == 1 &&
                EVP_DecryptUpdate(context, plain.mutableBytes, &outputLength, bytes + 12, (int)cipherLength) == 1 &&
                (size_t)outputLength == cipherLength &&
                EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_TAG, 16, (void *)(bytes + decodedLength - 16)) == 1 &&
                EVP_DecryptFinal_ex(context, (uint8_t *)plain.mutableBytes + outputLength, &finalLength) == 1) {
                decrypted = YES;
            }
        }
        EVP_CIPHER_CTX_free(context);
        ERR_clear_error();
        if (!decrypted) return nil;
        id object = OGCoreJSONObjectWithData(plain, NULL);
        if (![object isKindOfClass:[NSDictionary class]]) return nil;
        NSDictionary *document = object;
        id version = [document objectForKey:@"v"];
        if (version != nil) {
            if (![version isKindOfClass:[NSNumber class]] || [version doubleValue] != 1.0) return nil;
        }
        id urlValue = [document objectForKey:@"url"];
        if (![urlValue isKindOfClass:[NSString class]]) return nil;
        NSString *url = urlValue;
        NSString *lower = [url lowercaseString];
        if (![lower hasPrefix:@"https://"] && ![lower hasPrefix:@"http://"]) return nil;
        NSMutableCharacterSet *forbidden = [[NSCharacterSet controlCharacterSet] mutableCopy];
        [forbidden formUnionWithCharacterSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if ([url rangeOfCharacterFromSet:forbidden].location != NSNotFound) {
            [forbidden release];
            return nil;
        }
        [forbidden release];
        if (name) {
            id nameValue = [document objectForKey:@"n"];
            if ([nameValue isKindOfClass:[NSString class]]) {
                NSString *candidate = [nameValue stringByTrimmingCharactersInSet:
                    [NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (candidate.length != 0 &&
                    [candidate rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location == NSNotFound) {
                    *name = [[candidate copy] autorelease];
                }
            }
        }
        return url;
    }
    if (![scheme isEqualToString:@"add"] && ![scheme isEqualToString:@"import"]) return nil;
    if (payload.length == 0) return nil;
    NSString *lower = [payload lowercaseString];
    if (![lower hasPrefix:@"https://"] && ![lower hasPrefix:@"http://"]) return nil;
    NSMutableCharacterSet *forbidden = [[NSCharacterSet controlCharacterSet] mutableCopy];
    [forbidden formUnionWithCharacterSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([payload rangeOfCharacterFromSet:forbidden].location != NSNotFound) {
        [forbidden release];
        return nil;
    }
    [forbidden release];
    NSRange hash = [payload rangeOfString:@"#"];
    if (hash.location != NSNotFound) {
        NSString *fragment = [payload substringFromIndex:hash.location + 1];
        NSString *decoded = [fragment stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
        NSString *candidate = nil;
        if ([decoded isKindOfClass:[NSString class]]) {
            candidate = [decoded stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (candidate.length == 0 ||
                [candidate rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) {
                candidate = nil;
            }
        }
        if (name) *name = candidate;
    }
    return payload;
}

@end
