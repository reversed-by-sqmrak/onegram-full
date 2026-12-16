#import "AWGPremium.h"
#import "AWGBundle.h"
#import "AWGCrypto.h"
#import "VLESSConfig.h"
#import "VLESSSubscriptions.h"
#import "OGOnegramCore.h"
#import "OGCoreJSON.h"
#import "OGCoreSupport.h"
#import "OGCoreSocket.h"
#include <openssl/bio.h>
#include <openssl/crypto.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/pem.h>
#include <openssl/rand.h>
#include <openssl/rsa.h>
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

static const char kAWGPremiumGatewayPublicKey[] =
    "-----BEGIN PUBLIC KEY-----\n"
    "MIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEAj5mxl/4DL3Sk89ntxs5G\n"
    "X3JawGQWIoq6rvNkOzNGuNgedNS2+pi6hZl3Izl1Io9om4KiUlMT6mgLO1hTr9q+\n"
    "s7CYhlvroFA7ErucF+9L+7FCt0Igi0kIK/R2/vxd/2HaUrorn/aSvvutkYwbfxqW\n"
    "SwtzE+RuBeDWGvEt937OW0oqYONPYv9E4T56Dz/EZ6v2t8ejAnKLbGD/GocMmipK\n"
    "7etFSiSMAB2RmaztqTq4NleBepfO80XpYlW9pCSXuHcE8wxHczkzxsbyMAMsG/K3\n"
    "vUQY6qPtohqqzSSBwa/8u2ptNHBeor7l7DdYXeR/Nqcc4z92VUkZ5lOVR4evkS5V\n"
    "/wQqp5tnOJEj3NjUhEhXFoNEapbZd1bh6iQoUk7jC1TdvKJ/nPKGZAsHRpr0rNKz\n"
    "fx/N/Oo6lr2yh/+ps6VxTkbPmB6E85WOO3UvjImZUY0XQdBjWle/4iJLdEC77Nr0\n"
    "jXhdgeypucy6jkB6iBHMeVMlrNMEV7UxoBR/cCNx55zu/8sml5ByiDvCDT7sRomN\n"
    "NgVt5S/FaVjYuzFUifJ12ToChXFgESKFmuso7WluEaWvMIGREdrMrKQKHfYLOzWF\n"
    "2B5ZJDqw4o03fU4J/6rw61M1b+rjVpXMjPnzc2A+RgcjTvXv955gfZkwe4lt5wk/\n"
    "3j8zMVo3+zLrMTAaEeIUM0UCAwEAAQ==\n"
    "-----END PUBLIC KEY-----\n";

static const uint16_t kAWGPremiumGatewayPort = 80;
static const int kAWGPremiumGatewayTimeout = 20;
static const size_t kAWGPremiumMaximumResponse = 1024 * 1024;

static NSDictionary *AWGPremiumParseKey(id text) {
    NSDictionary *document = [AWGBundle documentFromText:text];
    id authValue = [document objectForKey:@"auth_data"];
    id apiValue = [document objectForKey:@"api_config"];
    NSDictionary *auth = [authValue isKindOfClass:[NSDictionary class]] ? authValue : nil;
    NSDictionary *api = [apiValue isKindOfClass:[NSDictionary class]] ? apiValue : nil;
    id version = [document objectForKey:@"config_version"];
    if (!auth || !api || ![version isKindOfClass:[NSNumber class]] || [version doubleValue] != 2.0) return nil;
    id apiKey = [auth objectForKey:@"api_key"];
    id serviceType = [api objectForKey:@"service_type"];
    id serviceProtocol = [api objectForKey:@"service_protocol"];
    id countryCode = [api objectForKey:@"user_country_code"];
    NSString *key = [apiKey isKindOfClass:[NSString class]] && [apiKey length] != 0 ? apiKey : nil;
    NSString *type = [serviceType isKindOfClass:[NSString class]] && [serviceType length] != 0 ? serviceType : nil;
    NSString *protocol = [serviceProtocol isKindOfClass:[NSString class]] && [serviceProtocol length] != 0 ? serviceProtocol : nil;
    NSString *country = [countryCode isKindOfClass:[NSString class]] && [countryCode length] != 0 ? countryCode : nil;
    if (!key || !type || !protocol || !country) return nil;
    return [NSDictionary dictionaryWithObjectsAndKeys:
        key, @"api_key", type, @"service_type", protocol, @"service_protocol", country, @"user_country_code", nil];
}

static char *AWGPremiumSeal(const char *publicKeyPEM, const void *input, size_t inputLength, uint8_t keyMaterial[64]) {
    if (!publicKeyPEM || !input || inputLength == 0 || inputLength > 65536 || !keyMaterial) return NULL;
    uint8_t aesKey[32], aesIV[32], salt[8];
    if (RAND_bytes(aesKey, sizeof(aesKey)) != 1 || RAND_bytes(aesIV, sizeof(aesIV)) != 1 ||
        RAND_bytes(salt, sizeof(salt)) != 1) {
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        return NULL;
    }
    unsigned char keyBase64[64], ivBase64[64], saltBase64[32];
    int keyBase64Length = EVP_EncodeBlock(keyBase64, aesKey, sizeof(aesKey));
    int ivBase64Length = EVP_EncodeBlock(ivBase64, aesIV, sizeof(aesIV));
    int saltBase64Length = EVP_EncodeBlock(saltBase64, salt, sizeof(salt));
    if (keyBase64Length <= 0 || ivBase64Length <= 0 || saltBase64Length <= 0) {
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        return NULL;
    }
    char keyJSON[512];
    int keyJSONLength = snprintf(keyJSON, sizeof(keyJSON),
        "{\"aes_key\":\"%.*s\",\"aes_iv\":\"%.*s\",\"aes_salt\":\"%.*s\"}",
        keyBase64Length, keyBase64, ivBase64Length, ivBase64, saltBase64Length, saltBase64);
    if (keyJSONLength <= 0 || (size_t)keyJSONLength >= sizeof(keyJSON)) {
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        return NULL;
    }

    BIO *bio = BIO_new_mem_buf(publicKeyPEM, -1);
    RSA *rsa = bio ? PEM_read_bio_RSA_PUBKEY(bio, NULL, NULL, NULL) : NULL;
    if (bio) BIO_free(bio);
    if (!rsa) {
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        ERR_clear_error();
        return NULL;
    }
    int rsaSize = RSA_size(rsa);
    unsigned char *rsaCipher = malloc((size_t)rsaSize);
    unsigned char *rsaBase64 = malloc((size_t)rsaSize * 2 + 4);
    if (!rsaCipher || !rsaBase64) {
        free(rsaCipher);
        free(rsaBase64);
        RSA_free(rsa);
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        return NULL;
    }
    int rsaCipherLength = RSA_public_encrypt(keyJSONLength, (unsigned char *)keyJSON, rsaCipher, rsa, RSA_PKCS1_PADDING);
    RSA_free(rsa);
    if (rsaCipherLength <= 0) {
        free(rsaCipher);
        free(rsaBase64);
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        ERR_clear_error();
        return NULL;
    }
    int rsaBase64Length = EVP_EncodeBlock(rsaBase64, rsaCipher, rsaCipherLength);
    OPENSSL_cleanse(rsaCipher, (size_t)rsaSize);
    free(rsaCipher);
    if (rsaBase64Length <= 0) {
        free(rsaBase64);
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        return NULL;
    }

    EVP_CIPHER_CTX *context = EVP_CIPHER_CTX_new();
    unsigned char *cipher = malloc(inputLength + 16);
    unsigned char *cipherBase64 = malloc((inputLength + 16) * 2 + 4);
    if (!context || !cipher || !cipherBase64) {
        if (context) EVP_CIPHER_CTX_free(context);
        free(cipher);
        free(cipherBase64);
        free(rsaBase64);
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        return NULL;
    }
    int outputLength = 0, finalLength = 0;
    BOOL encrypted = NO;
    if (EVP_EncryptInit_ex(context, EVP_aes_256_cbc(), NULL, aesKey, aesIV) == 1 &&
        EVP_EncryptUpdate(context, cipher, &outputLength, (const unsigned char *)input, (int)inputLength) == 1 &&
        EVP_EncryptFinal_ex(context, cipher + outputLength, &finalLength) == 1) {
        encrypted = YES;
    }
    EVP_CIPHER_CTX_free(context);
    int cipherLength = outputLength + finalLength;
    if (!encrypted || cipherLength <= 0) {
        free(cipher);
        free(cipherBase64);
        free(rsaBase64);
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        ERR_clear_error();
        return NULL;
    }
    int cipherBase64Length = EVP_EncodeBlock(cipherBase64, cipher, cipherLength);
    OPENSSL_cleanse(cipher, (size_t)cipherLength);
    free(cipher);
    if (cipherBase64Length <= 0) {
        free(cipherBase64);
        free(rsaBase64);
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        return NULL;
    }
    size_t envelopeLength = (size_t)rsaBase64Length + (size_t)cipherBase64Length + 48;
    char *envelope = malloc(envelopeLength);
    if (!envelope) {
        free(cipherBase64);
        free(rsaBase64);
        OPENSSL_cleanse(aesKey, sizeof(aesKey));
        OPENSSL_cleanse(aesIV, sizeof(aesIV));
        OPENSSL_cleanse(salt, sizeof(salt));
        return NULL;
    }
    int envelopeWritten = snprintf(envelope, envelopeLength,
        "{\"key_payload\":\"%.*s\",\"api_payload\":\"%.*s\"}",
        rsaBase64Length, rsaBase64, cipherBase64Length, cipherBase64);
    free(cipherBase64);
    free(rsaBase64);
    memcpy(keyMaterial, aesKey, 32);
    memcpy(keyMaterial + 32, aesIV, 32);
    OPENSSL_cleanse(aesKey, sizeof(aesKey));
    OPENSSL_cleanse(aesIV, sizeof(aesIV));
    OPENSSL_cleanse(salt, sizeof(salt));
    if (envelopeWritten <= 0 || (size_t)envelopeWritten >= envelopeLength) {
        free(envelope);
        return NULL;
    }
    return envelope;
}

static unsigned char *AWGPremiumOpen(const uint8_t keyMaterial[64], const unsigned char *ciphertext,
                                     size_t ciphertextLength, size_t *plaintextLength) {
    if (!keyMaterial || !ciphertext || ciphertextLength == 0 || ciphertextLength > kAWGPremiumMaximumResponse) return NULL;
    EVP_CIPHER_CTX *context = EVP_CIPHER_CTX_new();
    unsigned char *plaintext = malloc(ciphertextLength + 1);
    if (!context || !plaintext) {
        if (context) EVP_CIPHER_CTX_free(context);
        if (plaintext) free(plaintext);
        return NULL;
    }
    int outputLength = 0, finalLength = 0;
    BOOL decrypted = NO;
    if (EVP_DecryptInit_ex(context, EVP_aes_256_cbc(), NULL, keyMaterial, keyMaterial + 32) == 1 &&
        EVP_DecryptUpdate(context, plaintext, &outputLength, ciphertext, (int)ciphertextLength) == 1 &&
        EVP_DecryptFinal_ex(context, plaintext + outputLength, &finalLength) == 1) {
        decrypted = YES;
    }
    EVP_CIPHER_CTX_free(context);
    if (!decrypted) {
        free(plaintext);
        ERR_clear_error();
        return NULL;
    }
    size_t total = (size_t)outputLength + (size_t)finalLength;
    plaintext[total] = 0;
    if (plaintextLength) *plaintextLength = total;
    return plaintext;
}

static void AWGPremiumForget(void *keyMaterial) {
    if (keyMaterial) OPENSSL_cleanse(keyMaterial, 64);
}

static BOOL AWGPremiumSendAll(int fd, const void *bytes, size_t length) {
    const uint8_t *pointer = bytes;
    while (length > 0) {
        ssize_t sent = OGCoreSocketSend(fd, pointer, length);
        if (sent > 0) { pointer += sent; length -= (size_t)sent; continue; }
        if (sent < 0 && errno == EINTR) continue;
        return NO;
    }
    return YES;
}

static BOOL AWGPremiumReceiveExact(int fd, void *bytes, size_t length) {
    uint8_t *pointer = bytes;
    while (length > 0) {
        ssize_t received = recv(fd, pointer, length, 0);
        if (received > 0) { pointer += received; length -= (size_t)received; continue; }
        if (received < 0 && errno == EINTR) continue;
        return NO;
    }
    return YES;
}

static int AWGPremiumSocksConnect(uint16_t socksPort, const char *host, uint16_t port) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -1;
    if (OGCoreSocketPrepare(fd) < 0) { close(fd); return -1; }
    struct timeval timeout = {kAWGPremiumGatewayTimeout, 0};
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
    int yes = 1;
    setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, sizeof(yes));
    struct sockaddr_in address;
    memset(&address, 0, sizeof(address));
    address.sin_family = AF_INET;
    address.sin_port = htons(socksPort);
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (connect(fd, (struct sockaddr *)&address, sizeof(address)) != 0) { close(fd); return -1; }
    uint8_t greeting[3] = {5, 1, 0};
    uint8_t reply[2];
    if (!AWGPremiumSendAll(fd, greeting, sizeof(greeting)) ||
        !AWGPremiumReceiveExact(fd, reply, sizeof(reply)) || reply[0] != 5 || reply[1] != 0) {
        close(fd);
        return -1;
    }
    size_t hostLength = strlen(host);
    if (hostLength == 0 || hostLength > 255) { close(fd); return -1; }
    uint8_t request[4 + 1 + 255 + 2];
    size_t used = 0;
    request[used++] = 5;
    request[used++] = 1;
    request[used++] = 0;
    request[used++] = 3;
    request[used++] = (uint8_t)hostLength;
    memcpy(request + used, host, hostLength);
    used += hostLength;
    request[used++] = (uint8_t)(port >> 8);
    request[used++] = (uint8_t)port;
    uint8_t connectReply[10];
    if (!AWGPremiumSendAll(fd, request, used) ||
        !AWGPremiumReceiveExact(fd, connectReply, sizeof(connectReply)) ||
        connectReply[0] != 5 || connectReply[1] != 0) {
        close(fd);
        return -1;
    }
    return fd;
}

static int AWGPremiumDirectConnect(const char *host, uint16_t port, int *failure) {
    struct addrinfo hints;
    struct addrinfo *addresses = NULL;
    char portText[8];
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    snprintf(portText, sizeof(portText), "%u", (unsigned)port);
    if (getaddrinfo(host, portText, &hints, &addresses) != 0 || !addresses) {
        if (failure) *failure = 2;
        return -1;
    }
    int connected = -1;
    for (struct addrinfo *address = addresses; address && connected < 0; address = address->ai_next) {
        int fd = socket(address->ai_family, address->ai_socktype, address->ai_protocol);
        if (fd < 0) continue;
        if (OGCoreSocketPrepare(fd) < 0) { close(fd); continue; }
        int flags = fcntl(fd, F_GETFL, 0);
        if (flags < 0 || fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0) { close(fd); continue; }
        int rc = connect(fd, address->ai_addr, address->ai_addrlen);
        if (rc != 0 && errno == EINPROGRESS) {
            struct pollfd descriptor;
            descriptor.fd = fd;
            descriptor.events = POLLOUT;
            descriptor.revents = 0;
            int ready = poll(&descriptor, 1, kAWGPremiumGatewayTimeout * 1000);
            if (ready > 0) {
                int socketError = 0;
                socklen_t length = sizeof(socketError);
                if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &socketError, &length) == 0 && socketError == 0) rc = 0;
            }
        }
        if (rc == 0) {
            fcntl(fd, F_SETFL, flags);
            int yes = 1;
            setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, sizeof(yes));
            struct timeval timeout = {kAWGPremiumGatewayTimeout, 0};
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
            setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
            connected = fd;
            break;
        }
        close(fd);
    }
    freeaddrinfo(addresses);
    if (connected < 0 && failure) *failure = 3;
    return connected;
}

static const uint8_t *AWGPremiumFindBytes(const uint8_t *bytes, size_t length, const uint8_t *needle, size_t needleLength) {
    if (!bytes || !needle || needleLength == 0 || length < needleLength) return NULL;
    for (size_t i = 0; i + needleLength <= length; i++) {
        if (memcmp(bytes + i, needle, needleLength) == 0) return bytes + i;
    }
    return NULL;
}

static NSMutableData *AWGPremiumDecodeChunked(const uint8_t *bytes, size_t length, int *failure) {
    NSMutableData *decoded = [NSMutableData data];
    size_t position = 0;
    for (;;) {
        const uint8_t *lineEnd = AWGPremiumFindBytes(bytes + position, length - position, (const uint8_t *)"\r\n", 2);
        if (!lineEnd) { if (failure) *failure = 7; return nil; }
        size_t lineLength = (size_t)(lineEnd - (bytes + position));
        size_t chunkLength = 0;
        BOOL sawDigit = NO;
        for (size_t i = 0; i < lineLength; i++) {
            uint8_t c = bytes[position + i];
            if (c == ';') break;
            int digit;
            if (c >= '0' && c <= '9') digit = c - '0';
            else if (c >= 'a' && c <= 'f') digit = c - 'a' + 10;
            else if (c >= 'A' && c <= 'F') digit = c - 'A' + 10;
            else { if (failure) *failure = 7; return nil; }
            sawDigit = YES;
            if (chunkLength > 1048576 || chunkLength > (SIZE_MAX >> 4)) { if (failure) *failure = 8; return nil; }
            chunkLength = chunkLength * 16 + (size_t)digit;
        }
        if (!sawDigit) { if (failure) *failure = 7; return nil; }
        position += lineLength + 2;
        if (chunkLength == 0) return decoded;
        if (chunkLength > length - position) { if (failure) *failure = 7; return nil; }
        if (decoded.length + chunkLength > kAWGPremiumMaximumResponse) { if (failure) *failure = 8; return nil; }
        [decoded appendBytes:bytes + position length:chunkLength];
        position += chunkLength;
        if (position + 2 > length || bytes[position] != '\r' || bytes[position + 1] != '\n') {
            if (failure) *failure = 7;
            return nil;
        }
        position += 2;
    }
}

static NSMutableData *AWGPremiumHTTPPost(NSString *path, NSData *body, uint16_t socksPort, int *httpStatus, int *failure) {
    if (failure) *failure = 0;
    if (httpStatus) *httpStatus = 0;
    const char *host = "gw.amnezia.org";
    int fd = -1;
    int localFailure = 0;
    if (socksPort > 0) {
        fd = AWGPremiumSocksConnect(socksPort, host, kAWGPremiumGatewayPort);
        if (fd < 0) localFailure = 3;
    } else {
        fd = AWGPremiumDirectConnect(host, kAWGPremiumGatewayPort, &localFailure);
    }
    if (fd < 0) {
        if (failure) *failure = localFailure ? localFailure : 3;
        return nil;
    }
    NSString *header = [NSString stringWithFormat:
        @"POST %@ HTTP/1.1\r\nHost: %@\r\nContent-Type: application/json\r\nAccept: application/json\r\nConnection: close\r\nContent-Length: %lu\r\n\r\n",
        path, [NSString stringWithUTF8String:host], (unsigned long)body.length];
    NSData *headerData = [header dataUsingEncoding:NSUTF8StringEncoding];
    if (!AWGPremiumSendAll(fd, headerData.bytes, headerData.length) ||
        (body.length > 0 && !AWGPremiumSendAll(fd, body.bytes, body.length))) {
        close(fd);
        if (failure) *failure = 6;
        return nil;
    }
    NSMutableData *raw = [NSMutableData data];
    uint8_t buffer[8192];
    BOOL timedOut = NO;
    for (;;) {
        ssize_t received = recv(fd, buffer, sizeof(buffer), 0);
        if (received > 0) {
            if (raw.length + (NSUInteger)received > kAWGPremiumMaximumResponse) {
                close(fd);
                if (failure) *failure = 8;
                return nil;
            }
            [raw appendBytes:buffer length:(NSUInteger)received];
            continue;
        }
        if (received == 0) break;
        if (errno == EINTR) continue;
        if (errno == EAGAIN || errno == EWOULDBLOCK || errno == ETIMEDOUT) { timedOut = YES; break; }
        close(fd);
        if (failure) *failure = 6;
        return nil;
    }
    close(fd);
    if (timedOut) {
        if (failure) *failure = 9;
        return nil;
    }
    const uint8_t *bytes = raw.bytes;
    size_t length = raw.length;
    const uint8_t *headEnd = AWGPremiumFindBytes(bytes, length, (const uint8_t *)"\r\n\r\n", 4);
    if (!headEnd) {
        if (failure) *failure = 7;
        return nil;
    }
    size_t headerLength = (size_t)(headEnd - bytes);
    const uint8_t *lineEnd = AWGPremiumFindBytes(bytes, headerLength, (const uint8_t *)"\r\n", 2);
    if (!lineEnd) {
        if (failure) *failure = 7;
        return nil;
    }
    char statusLine[128];
    size_t statusLineLength = (size_t)(lineEnd - bytes);
    if (statusLineLength >= sizeof(statusLine)) {
        if (failure) *failure = 7;
        return nil;
    }
    memcpy(statusLine, bytes, statusLineLength);
    statusLine[statusLineLength] = 0;
    int status = 0;
    if (sscanf(statusLine, "HTTP/%*s %d", &status) != 1 || status < 100 || status > 599) {
        if (failure) *failure = 7;
        return nil;
    }
    long contentLength = -1;
    BOOL chunked = NO;
    size_t position = statusLineLength + 2;
    while (position < headerLength) {
        const uint8_t *next = AWGPremiumFindBytes(bytes + position, headerLength - position, (const uint8_t *)"\r\n", 2);
        size_t lineLength = next ? (size_t)(next - (bytes + position)) : headerLength - position;
        if (lineLength == 0) break;
        char line[1024];
        if (lineLength >= sizeof(line)) lineLength = sizeof(line) - 1;
        memcpy(line, bytes + position, lineLength);
        line[lineLength] = 0;
        if (strncasecmp(line, "Content-Length:", 15) == 0) {
            contentLength = strtol(line + 15, NULL, 10);
            if (contentLength < 0) contentLength = -1;
        } else if (strncasecmp(line, "Transfer-Encoding:", 18) == 0) {
            if (strcasestr(line + 18, "chunked") != NULL) chunked = YES;
        }
        if (!next) break;
        position += lineLength + 2;
    }
    const uint8_t *bodyBytes = headEnd + 4;
    size_t bodyLength = length - (size_t)(bodyBytes - bytes);
    NSMutableData *result = nil;
    if (chunked) {
        result = AWGPremiumDecodeChunked(bodyBytes, bodyLength, failure);
        if (!result) return nil;
    } else if (contentLength >= 0) {
        if ((size_t)contentLength > kAWGPremiumMaximumResponse) {
            if (failure) *failure = 8;
            return nil;
        }
        if (bodyLength < (size_t)contentLength) {
            if (failure) *failure = 7;
            return nil;
        }
        result = [NSMutableData dataWithBytes:bodyBytes length:(size_t)contentLength];
    } else {
        if (bodyLength > kAWGPremiumMaximumResponse) {
            if (failure) *failure = 8;
            return nil;
        }
        result = [NSMutableData dataWithBytes:bodyBytes length:bodyLength];
    }
    if (httpStatus) *httpStatus = status;
    return result;
}

static NSString *AWGPremiumFlagForCode(NSString *code) {
    if (code.length != 2) return nil;
    NSString *upper = [code uppercaseString];
    unichar first = [upper characterAtIndex:0];
    unichar second = [upper characterAtIndex:1];
    if (first < 'A' || first > 'Z' || second < 'A' || second > 'Z') return nil;
    unichar characters[4];
    characters[0] = 0xD83C;
    characters[1] = (unichar)(0xDDE6 + (first - 'A'));
    characters[2] = 0xD83C;
    characters[3] = (unichar)(0xDDE6 + (second - 'A'));
    return [NSString stringWithCharacters:characters length:4];
}

static NSNumber *AWGPremiumParseExpiry(NSString *text) {
    if (![text isKindOfClass:[NSString class]] || text.length == 0) return nil;
    const char *value = [text UTF8String];
    if (!value) return nil;
    int year = 0, month = 0, day = 0, hour = 0, minute = 0, second = 0, consumed = 0;
    if (sscanf(value, "%4d-%2d-%2d%*1[ T]%2d:%2d:%2d%n", &year, &month, &day, &hour, &minute, &second, &consumed) != 6) return nil;
    if (year < 2000 || year > 2200 || month < 1 || month > 12 || day < 1 || day > 31 || hour > 23 || minute > 59 || second > 60) return nil;
    const char *position = value + consumed;
    if (*position == '.') {
        position++;
        while (*position >= '0' && *position <= '9') position++;
    }
    int offsetSeconds = 0;
    if (*position == 0 || *position == 'Z') {
        offsetSeconds = 0;
    } else if (*position == '+' || *position == '-') {
        int offsetHour = 0, offsetMinute = 0;
        if (sscanf(position + 1, "%2d:%2d", &offsetHour, &offsetMinute) != 2 ||
            offsetHour > 23 || offsetMinute > 59) return nil;
        offsetSeconds = (*position == '-' ? -1 : 1) * (offsetHour * 3600 + offsetMinute * 60);
    } else {
        return nil;
    }
    struct tm parts;
    memset(&parts, 0, sizeof(parts));
    parts.tm_year = year - 1900;
    parts.tm_mon = month - 1;
    parts.tm_mday = day;
    parts.tm_hour = hour;
    parts.tm_min = minute;
    parts.tm_sec = second;
    time_t timestamp = timegm(&parts);
    if (timestamp == (time_t)-1) return nil;
    return [NSNumber numberWithLongLong:(long long)timestamp - offsetSeconds];
}

@implementation AWGPremium

+ (AWGPremium *)shared {
    static AWGPremium *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        instance = [[AWGPremium alloc] init];
    });
    return instance;
}

+ (BOOL)isKeyText:(id)text {
    return AWGPremiumParseKey(text) != nil;
}

- (NSMutableData *)postBody:(NSData *)body
                       path:(NSString *)path
                  socksPort:(unsigned short)socksPort
                  statusCode:(int *)statusCode
                  unreachable:(BOOL *)unreachable
                       error:(NSString **)error {
    if (unreachable) *unreachable = YES;
    if (statusCode) *statusCode = 0;
    int failure = 0;
    int httpStatus = 0;
    NSMutableData *response = AWGPremiumHTTPPost(path, body, socksPort, &httpStatus, &failure);
    if (failure == 0 && response) {
        if (unreachable) *unreachable = NO;
        if (statusCode) *statusCode = httpStatus;
        return response;
    }
    BOOL unreachableValue = YES;
    if (failure != 2 && failure != 3) {
        if (failure != 6 && failure != 9) unreachableValue = (failure == 7);
    }
    if (unreachable) *unreachable = unreachableValue;
    if (error) {
        if (failure == 9) *error = @"Шлюз Amnezia не ответил вовремя";
        else if (failure == 8 || failure == 11) *error = @"Ответ шлюза Amnezia слишком большой";
        else *error = @"Не удалось связаться со шлюзом Amnezia";
    }
    return nil;
}

- (id)exchange:(NSDictionary *)request
          path:(NSString *)path
     apiStatus:(int *)apiStatus
         error:(NSString **)error {
    if (apiStatus) *apiStatus = 0;
    NSData *json = OGCoreJSONDataWithObject(request, NULL);
    if (json.length == 0) {
        if (error) *error = @"Не удалось зашифровать запрос к шлюзу Amnezia";
        return nil;
    }
    uint8_t keyMaterial[64];
    char *sealed = AWGPremiumSeal(kAWGPremiumGatewayPublicKey, json.bytes, json.length, keyMaterial);
    if (!sealed) {
        if (error) *error = @"Не удалось зашифровать запрос к шлюзу Amnezia";
        return nil;
    }
    NSData *body = [NSData dataWithBytesNoCopy:sealed length:strlen(sealed) freeWhenDone:YES];
    uint16_t socksPort = [[OGOnegramCore sharedCore] socksPort];
    BOOL unreachable = NO;
    int statusCode = 0;
    NSString *transportError = nil;
    NSData *response = nil;
    if (socksPort != 0) {
        response = [self postBody:body path:path socksPort:socksPort statusCode:&statusCode
                      unreachable:&unreachable error:&transportError];
        if (!response && !unreachable) {
            // the gateway was reached but rejected the tunneled fetch, do not retry
        } else if (!response) {
            response = [self postBody:body path:path socksPort:0 statusCode:&statusCode
                          unreachable:&unreachable error:&transportError];
        }
    } else {
        response = [self postBody:body path:path socksPort:0 statusCode:&statusCode
                      unreachable:&unreachable error:&transportError];
    }
    if (!response) {
        AWGPremiumForget(keyMaterial);
        if (error) *error = transportError;
        return nil;
    }
    size_t plainLength = 0;
    unsigned char *plain = AWGPremiumOpen(keyMaterial, response.bytes, response.length, &plainLength);
    AWGPremiumForget(keyMaterial);
    if (!plain) {
        id parsed = OGCoreJSONObjectWithData(response, NULL);
        NSDictionary *document = [parsed isKindOfClass:[NSDictionary class]] ? parsed : nil;
        id statusValue = [document objectForKey:@"http_status"];
        if ([statusValue isKindOfClass:[NSNumber class]]) {
            int status = [statusValue intValue];
            if (status < 300) status = 0;
            if (apiStatus) *apiStatus = status;
            if (status != 0) {
                if (error) *error = [NSString stringWithFormat:@"Шлюз Amnezia отклонил запрос (%ld)", (long)status];
                return nil;
            }
        } else if (apiStatus) {
            *apiStatus = 0;
        }
        if (error) {
            *error = statusCode == 200 ? @"Ответ шлюза Amnezia не расшифровался"
                                       : [NSString stringWithFormat:@"Шлюз Amnezia ответил HTTP %d", statusCode];
        }
        return nil;
    }
    NSData *plainData = [NSData dataWithBytes:plain length:plainLength];
    id parsed = OGCoreJSONObjectWithData(plainData, NULL);
    OPENSSL_cleanse(plain, plainLength);
    free(plain);
    NSDictionary *document = [parsed isKindOfClass:[NSDictionary class]] ? parsed : nil;
    if (!document) {
        if (error) *error = @"Шлюз Amnezia прислал неверный ответ";
        return nil;
    }
    id statusValue = [document objectForKey:@"http_status"];
    if ([statusValue isKindOfClass:[NSNumber class]]) {
        int status = [statusValue intValue];
        if (status < 300) status = 0;
        if (apiStatus) *apiStatus = status;
        if (status != 0) {
            id messageValue = [document objectForKey:@"message"];
            NSString *message = [messageValue isKindOfClass:[NSString class]] && [messageValue length] != 0 ? messageValue : @"";
            NSString *lower = [message lowercaseString];
            NSString *text = @"Шлюз Amnezia не знает этот ключ";
            if (status <= 500) {
                if (status <= 428) {
                    if (status >> 1 <= 0xD2) {
                        switch (status) {
                            case 402:
                                if ([document objectForKey:@"captcha_id"] == nil &&
                                    [document objectForKey:@"captcha_image"] == nil && lower.length != 0 &&
                                    [lower rangeOfString:@"captcha"].location == NSNotFound &&
                                    [lower rangeOfString:@"rate limit"].location == NSNotFound) {
                                    text = @"Подписка Amnezia Premium не активна";
                                } else {
                                    text = @"Шлюз Amnezia просит пройти капчу, попробуйте позже";
                                }
                                break;
                            case 404:
                                break;
                            case 408:
                                text = @"Шлюз Amnezia не ответил вовремя";
                                break;
                            case 409:
                                if (lower.length != 0 && [lower rangeOfString:@"trial"].location != NSNotFound) {
                                    text = @"Пробный период этого ключа уже использован";
                                } else {
                                    text = @"Достигнут лимит устройств подписки Amnezia Premium";
                                }
                                break;
                            default:
                                text = nil;
                                break;
                        }
                    } else if (status == 422) {
                        text = [message isEqualToString:@"Failed to retrieve subscription information. Is it activated?"]
                            ? @"Срок подписки Amnezia Premium истёк" : @"Шлюз Amnezia отклонил запрос (422)";
                    } else {
                        text = nil;
                    }
                } else if (status == 429) {
                    text = @"Слишком много запросов к шлюзу Amnezia, попробуйте позже";
                } else {
                    text = nil;
                }
            } else if (status == 501) {
                text = @"Шлюз Amnezia требует более новую версию клиента";
            } else {
                text = nil;
            }
            if (text == nil) {
                NSArray *parts = [message componentsSeparatedByCharactersInSet:[NSCharacterSet controlCharacterSet]];
                NSString *joined = [parts componentsJoinedByString:@" "];
                if (joined.length >= 97) joined = [joined substringToIndex:96];
                text = joined.length != 0
                    ? [NSString stringWithFormat:@"Ошибка шлюза Amnezia %d: %@", status, joined]
                    : [NSString stringWithFormat:@"Ошибка шлюза Amnezia %d", status];
            }
            if (error) *error = text;
            return nil;
        }
    } else if (apiStatus) {
        *apiStatus = 0;
    }
    return document;
}

- (id)requestForFields:(NSDictionary *)fields
               country:(NSString *)country
          installation:(NSString *)installation {
    id apiKey = [fields objectForKey:@"api_key"];
    NSDictionary *authData = [NSDictionary dictionaryWithObject:(apiKey ?: @"") forKey:@"api_key"];
    id countryCode = [fields objectForKey:@"user_country_code"];
    id serviceType = [fields objectForKey:@"service_type"];
    NSMutableDictionary *request = [NSMutableDictionary dictionaryWithObjectsAndKeys:
        authData, @"auth_data",
        (countryCode ?: @""), @"user_country_code",
        (serviceType ?: @""), @"service_type",
        @"ios", @"os_version",
        @"Onegram", @"cli_name",
        @"5.1.0.6", @"app_version",
        (installation ?: @""), @"installation_uuid", nil];
    if (country.length != 0) [request setObject:country forKey:@"server_country_code"];
    return request;
}

- (id)profileForKey:(NSString *)key
            country:(NSString *)country
       installation:(NSString *)installation
              error:(NSString **)error {
    NSDictionary *parsed = AWGPremiumParseKey(key);
    if (!parsed) {
        if (error) *error = @"Это не ключ Amnezia Premium";
        return nil;
    }
    NSData *privateKey = [AWGCrypto generatePrivateKey];
    NSData *publicKey = privateKey ? [AWGCrypto publicKeyFromPrivateKey:privateKey] : nil;
    if (!privateKey || !publicKey) {
        if (error) *error = @"Не удалось создать ключ WireGuard";
        return nil;
    }
    NSMutableDictionary *request = [NSMutableDictionary dictionaryWithDictionary:
        [self requestForFields:parsed country:country installation:installation]];
    id serviceProtocol = [parsed objectForKey:@"service_protocol"];
    if (serviceProtocol) [request setObject:serviceProtocol forKey:@"service_protocol"];
    [request setObject:[AWGCrypto base64Encode:publicKey] forKey:@"public_key"];
    NSArray *languages = [NSLocale preferredLanguages];
    NSString *language = nil;
    if (languages.count != 0) language = [[languages objectAtIndex:0] lowercaseString];
    NSString *appLanguage = language.length >= 2 ? [language substringToIndex:2] : @"en";
    [request setObject:appLanguage forKey:@"app_language"];
    [request setObject:@"github" forKey:@"distribution"];
    int apiStatus = 0;
    id response = [self exchange:request path:@"/v1/config" apiStatus:&apiStatus error:error];
    if (!response) return nil;
    id configValue = [response objectForKey:@"config"];
    NSDictionary *document = [AWGBundle documentFromText:configValue];
    if (!document) {
        if (error) *error = @"Шлюз Amnezia не прислал конфигурацию";
        return nil;
    }
    id containersValue = [document objectForKey:@"containers"];
    NSArray *containers = [containersValue isKindOfClass:[NSArray class]] ? containersValue : nil;
    id defaultValue = [document objectForKey:@"defaultContainer"];
    NSString *defaultContainer = [defaultValue isKindOfClass:[NSString class]] && [defaultValue length] != 0 ? defaultValue : nil;
    NSDictionary *selectedProtocol = nil;
    if (defaultContainer) {
        for (id item in containers) {
            if (![item isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *entry = item;
            id containerValue = [entry objectForKey:@"container"];
            NSString *container = [containerValue isKindOfClass:[NSString class]] && [containerValue length] != 0 ? containerValue : nil;
            if (![container isEqualToString:defaultContainer]) continue;
            for (NSString *platform in [NSArray arrayWithObjects:@"awg", @"wireguard", nil]) {
                id candidate = [entry objectForKey:platform];
                if ([candidate isKindOfClass:[NSDictionary class]]) { selectedProtocol = candidate; break; }
            }
            if (selectedProtocol) break;
        }
    }
    if (!selectedProtocol) {
        for (id item in containers) {
            if (![item isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *entry = item;
            for (NSString *platform in [NSArray arrayWithObjects:@"awg", @"wireguard", nil]) {
                id candidate = [entry objectForKey:platform];
                if ([candidate isKindOfClass:[NSDictionary class]]) { selectedProtocol = candidate; break; }
            }
            if (selectedProtocol) break;
        }
    }
    if (!selectedProtocol) selectedProtocol = [NSDictionary dictionary];
    id lastConfig = [selectedProtocol objectForKey:@"last_config"];
    NSDictionary *lastConfigDictionary = nil;
    if ([lastConfig isKindOfClass:[NSDictionary class]]) {
        lastConfigDictionary = lastConfig;
    } else if ([lastConfig isKindOfClass:[NSString class]] && [lastConfig length] != 0) {
        NSData *data = [lastConfig dataUsingEncoding:NSUTF8StringEncoding];
        id parsedLast = OGCoreJSONObjectWithData(data, NULL);
        if ([parsedLast isKindOfClass:[NSDictionary class]]) lastConfigDictionary = parsedLast;
    }
    id configStringValue = [lastConfigDictionary objectForKey:@"config"];
    NSString *configText = [configStringValue isKindOfClass:[NSString class]] && [configStringValue length] != 0 ? configStringValue : nil;
    if (!configText) {
        if (error) *error = @"В ответе шлюза Amnezia нет конфигурации AmneziaWG";
        return nil;
    }
    if ([configText rangeOfString:@"$WIREGUARD_CLIENT_PRIVATE_KEY"].location == NSNotFound) {
        if (error) *error = @"В конфигурации Amnezia Premium нет места для ключа";
        return nil;
    }
    NSString *replaced = [configText stringByReplacingOccurrencesOfString:@"$WIREGUARD_CLIENT_PRIVATE_KEY"
                                                               withString:[AWGCrypto base64Encode:privateKey]];
    NSArray *lines = nil;
    if ([replaced rangeOfString:@"$WIREGUARD"].location == NSNotFound) lines = [VLESSConfig linesFromText:replaced];
    if (lines.count != 1) {
        if (error) *error = @"Конфигурация Amnezia Premium не поддерживается";
        return nil;
    }
    VLESSConfig *config = [VLESSConfig configFromURI:[lines objectAtIndex:0]];
    if (!config) {
        if (error) *error = @"Конфигурация Amnezia Premium не поддерживается";
        return nil;
    }
    if (![config isSupported]) {
        if (error) *error = [config unsupportedReason];
        return nil;
    }
    id apiConfigValue = [document objectForKey:@"api_config"];
    NSDictionary *apiConfig = [apiConfigValue isKindOfClass:[NSDictionary class]] ? apiConfigValue : nil;
    id availableCountriesValue = [apiConfig objectForKey:@"available_countries"];
    NSMutableArray *countries = [NSMutableArray array];
    if ([availableCountriesValue isKindOfClass:[NSArray class]]) {
        for (id item in availableCountriesValue) {
            if (![item isKindOfClass:[NSDictionary class]]) continue;
            NSDictionary *entry = item;
            id codeValue = [entry objectForKey:@"server_country_code"];
            id nameValue = [entry objectForKey:@"server_country_name"];
            id protocolsValue = [entry objectForKey:@"available_protocols"];
            NSString *code = [codeValue isKindOfClass:[NSString class]] && [codeValue length] != 0 ? codeValue : nil;
            NSString *name = [nameValue isKindOfClass:[NSString class]] && [nameValue length] != 0 ? nameValue : nil;
            if (!code || code.length > 64 || !name) continue;
            NSMutableCharacterSet *forbidden = [[NSCharacterSet whitespaceAndNewlineCharacterSet] mutableCopy];
            [forbidden formUnionWithCharacterSet:[NSCharacterSet controlCharacterSet]];
            BOOL codeValid = [code rangeOfCharacterFromSet:forbidden].location == NSNotFound;
            [forbidden release];
            if (!codeValid) continue;
            if (protocolsValue != nil && ![protocolsValue isKindOfClass:[NSArray class]]) continue;
            if ([protocolsValue isKindOfClass:[NSArray class]] && [protocolsValue count] != 0 &&
                ![protocolsValue containsObject:@"awg"]) continue;
            NSMutableDictionary *entryOut = [NSMutableDictionary dictionaryWithObjectsAndKeys:
                code, @"code", name, @"name", nil];
            id localizationValue = [entry objectForKey:@"server_country_code_l10n"];
            NSString *localization = [localizationValue isKindOfClass:[NSString class]] && [localizationValue length] != 0 ? localizationValue : nil;
            if (localization.length == 2) [entryOut setObject:[localization lowercaseString] forKey:@"flag"];
            [countries addObject:entryOut];
        }
    }
    id documentCountryValue = [document objectForKey:@"server_country_code"];
    NSString *documentCountry = [documentCountryValue isKindOfClass:[NSString class]] && [documentCountryValue length] != 0 ? documentCountryValue : nil;
    NSString *countryCode = nil;
    if (documentCountry.length != 0 && documentCountry.length <= 64) {
        NSMutableCharacterSet *forbidden = [[NSCharacterSet whitespaceAndNewlineCharacterSet] mutableCopy];
        [forbidden formUnionWithCharacterSet:[NSCharacterSet controlCharacterSet]];
        if ([documentCountry rangeOfCharacterFromSet:forbidden].location == NSNotFound) countryCode = documentCountry;
        [forbidden release];
    }
    id documentCountryNameValue = [document objectForKey:@"server_country_name"];
    NSString *countryName = [documentCountryNameValue isKindOfClass:[NSString class]] && [documentCountryNameValue length] != 0 ? documentCountryNameValue : nil;
    if (!countryName) countryName = countryCode;
    id flagValue = nil;
    for (NSDictionary *entry in countries) {
        id entryCode = [entry objectForKey:@"code"];
        if ([entryCode isKindOfClass:[NSString class]] && [entryCode isEqualToString:countryCode]) {
            flagValue = [entry objectForKey:@"flag"];
            break;
        }
    }
    if (!flagValue) flagValue = countryCode;
    NSString *flag = nil;
    if ([flagValue isKindOfClass:[NSString class]] && [flagValue length] == 2) flag = AWGPremiumFlagForCode(flagValue);
    NSString *title = @"Amnezia Premium";
    if (countryName.length != 0) {
        title = countryName;
        if (flag) title = [NSString stringWithFormat:@"%@ %@", flag, countryName];
    }
    NSNumber *expire = nil;
    id publicKeyConfigValue = [apiConfig objectForKey:@"public_key"];
    NSDictionary *publicKeyConfig = [publicKeyConfigValue isKindOfClass:[NSDictionary class]] ? publicKeyConfigValue : nil;
    id expiryValue = [publicKeyConfig objectForKey:@"expires_at"];
    NSString *expiry = [expiryValue isKindOfClass:[NSString class]] && [expiryValue length] != 0 ? expiryValue : nil;
    if (expiry) expire = AWGPremiumParseExpiry(expiry);
    NSString *line = [VLESSConfig line:[lines objectAtIndex:0] named:title];
    NSMutableDictionary *profile = [NSMutableDictionary dictionaryWithObjectsAndKeys:
        key, @"key",
        (countryCode ?: @""), @"country",
        (countryName ?: @""), @"countryName",
        countries, @"countries",
        (line ?: @""), @"line", nil];
    if (expire) [profile setObject:expire forKey:@"expire"];
    return profile;
}

- (id)releaseKey:(NSString *)key
         country:(NSString *)country
    installation:(NSString *)installation {
    NSString *result = @"Сохранённый ключ не читается";
    NSDictionary *parsed = AWGPremiumParseKey(key);
    if (parsed) {
        result = nil;
        NSDictionary *fields = [self requestForFields:parsed country:country installation:installation];
        int apiStatus = 0;
        NSString *exchangeError = nil;
        id response = [self exchange:fields path:@"/v1/revoke_config" apiStatus:&apiStatus error:&exchangeError];
        if (!response && apiStatus != 404) {
            result = @"Шлюз Amnezia не ответил";
            if (exchangeError) return exchangeError;
        }
    }
    return result;
}

- (BOOL)storeProfileForKey:(NSString *)key country:(NSString *)country error:(NSString **)error {
    VLESSSubscriptions *subscriptions = [VLESSSubscriptions shared];
    NSString *installation = [subscriptions premiumInstallation:error];
    if (!installation) return NO;
    NSString *profileError = nil;
    id profile = [self profileForKey:key country:country installation:installation error:&profileError];
    if (profile) return [subscriptions storePremium:profile error:error];
    if (error) *error = profileError;
    return NO;
}

- (BOOL)activateKey:(NSString *)key error:(NSString **)error {
    NSString *trimmed = [key stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!AWGPremiumParseKey(trimmed)) {
        if (error) *error = @"Это не ключ Amnezia Premium";
        return NO;
    }
    BOOL result = NO;
    @synchronized (self) {
        VLESSSubscriptions *subscriptions = [VLESSSubscriptions shared];
        NSDictionary *previous = [subscriptions premium];
        if ([self storeProfileForKey:trimmed country:@"" error:error]) {
            result = YES;
            id previousKey = [previous objectForKey:@"key"];
            if (previousKey != nil && ![previousKey isEqualToString:trimmed]) {
                id previousCountry = [previous objectForKey:@"country"];
                NSString *installation = [subscriptions premiumInstallation:NULL];
                if ([self releaseKey:previousKey country:previousCountry installation:installation] != nil) {
                    DLog(@"[amnezia] previous premium key slot not released: %@", previousKey);
                }
            }
        }
    }
    return result;
}

- (BOOL)selectCountry:(NSString *)country error:(NSString **)error {
    BOOL result = NO;
    @synchronized (self) {
        VLESSSubscriptions *subscriptions = [VLESSSubscriptions shared];
        NSDictionary *premium = [subscriptions premium];
        if (!premium) {
            if (error) *error = @"Ключ Amnezia Premium не добавлен";
            return NO;
        }
        BOOL found = NO;
        for (NSDictionary *entry in [premium objectForKey:@"countries"]) {
            id code = [entry objectForKey:@"code"];
            if ([code isKindOfClass:[NSString class]] && [code isEqualToString:country]) { found = YES; break; }
        }
        if (!found) {
            if (error) *error = @"Эта страна недоступна";
            return NO;
        }
        id key = [premium objectForKey:@"key"];
        result = [self storeProfileForKey:key country:country error:error];
    }
    return result;
}

- (BOOL)refresh:(NSString **)error {
    BOOL result = NO;
    @synchronized (self) {
        VLESSSubscriptions *subscriptions = [VLESSSubscriptions shared];
        NSDictionary *premium = [subscriptions premium];
        if (!premium) {
            if (error) *error = @"Ключ Amnezia Premium не добавлен";
            return NO;
        }
        result = [self storeProfileForKey:[premium objectForKey:@"key"]
                                  country:[premium objectForKey:@"country"]
                                    error:error];
    }
    return result;
}

- (BOOL)forget:(NSString **)message error:(NSString **)error {
    if (message) *message = nil;
    BOOL result = YES;
    @synchronized (self) {
        VLESSSubscriptions *subscriptions = [VLESSSubscriptions shared];
        NSDictionary *premium = [subscriptions premium];
        if (premium) {
            NSString *installation = [subscriptions premiumInstallation:NULL];
            NSString *failure = nil;
            if (!installation) {
                failure = @"Нет идентификатора устройства";
            } else {
                failure = [self releaseKey:[premium objectForKey:@"key"]
                                   country:[premium objectForKey:@"country"]
                              installation:installation];
            }
            result = NO;
            if ([subscriptions storePremium:nil error:error]) {
                if (!failure) {
                    result = YES;
                } else if (message) {
                    *message = failure;
                    result = YES;
                }
            }
        }
    }
    return result;
}

@end
