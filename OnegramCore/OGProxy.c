#include "OGProxyInternal.h"
#include "OGProxy.h"

#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <openssl/evp.h>
#include <openssl/md5.h>
#include <openssl/sha.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <time.h>

#define OG_PROXY_RANDOM_BYTES(dst, length) do { \
    size_t og_random_offset = 0; \
    while (og_random_offset < (length)) { \
        uint32_t og_random_value = arc4random(); \
        size_t og_random_take = (length) - og_random_offset; \
        if (og_random_take > sizeof(og_random_value)) og_random_take = sizeof(og_random_value); \
        memcpy((uint8_t *)(dst) + og_random_offset, &og_random_value, og_random_take); \
        og_random_offset += og_random_take; \
    } \
} while (0)

struct OGProxyCodec {
    OGProxyOptions options;
    int udpMode;
    char host[256];
    uint16_t port;
    int headerSent;
    int responseHeaderDone;
    int ended;
    OGProxyBuffer input;
    OGProxyBuffer udpInput;

    OGSSKeyMaterial keyMaterial;
    OGSSAEADContext writeContext;
    OGSSAEADContext readContext;
    uint8_t writeNonce[24];
    uint8_t readNonce[24];
    int ssState;
    int ssChunkLength;
    int ssChunkKnown;
    uint8_t requestSalt[32];

    uint8_t vmessRandom1[16];
    uint8_t vmessRandom2[16];
    uint8_t vmessResponseByte;
    uint8_t vmessSha1[16];
    uint8_t vmessSha2[16];
    OGSSAEADContext vmessWriteContext;
    OGSSAEADContext vmessReadContext;
    OGSHAKE128 vmessWriteShake;
    OGSHAKE128 vmessReadShake;
    uint16_t vmessWriteCounter;
    uint16_t vmessReadCounter;
    int vmessBodyLengthKnown;
    int vmessPadding;
    int vmessChunkLength;
};

static uint64_t readBigEndian64(const uint8_t *bytes)
{
    uint64_t value = 0;
    for (int i = 0; i < 8; i++) value = (value << 8) | bytes[i];
    return value;
}

static int withinThirtySeconds(uint64_t timestamp)
{
    uint64_t now = (uint64_t)time(NULL);
    uint64_t difference = now > timestamp ? now - timestamp : timestamp - now;
    return difference <= 30;
}

static uint32_t crc32Value(const uint8_t *bytes, size_t length)
{
    uint32_t value = 0xFFFFFFFFu;
    for (size_t i = 0; i < length; i++) {
        value ^= bytes[i];
        for (int bit = 0; bit < 8; bit++) {
            value = (value >> 1) ^ (0xEDB88320u & (uint32_t)(-(int32_t)(value & 1u)));
        }
    }
    return ~value;
}

static uint32_t fnv1a(const uint8_t *bytes, size_t length)
{
    uint32_t value = 0x811C9DC5u;
    for (size_t i = 0; i < length; i++) {
        value ^= bytes[i];
        value *= 16777619u;
    }
    return value;
}

static void incrementNonce(uint8_t *nonce, int length)
{
    for (int i = 0; i < length; i++) {
        nonce[i] = (uint8_t)(nonce[i] + 1);
        if (nonce[i] != 0) break;
    }
}

int OGProxyBufferAppend(OGProxyBuffer *buffer, const void *bytes, size_t length)
{
    if (!buffer) return 0;
    if (length == 0) return 1;
    if (!bytes) return 0;
    if (length > 0xFFFFFFFFu - buffer->length) return 0;
    unsigned int needed = buffer->length + (unsigned int)length;
    if (needed > buffer->capacity) {
        unsigned int capacity = buffer->capacity ? buffer->capacity : 4096u;
        while (capacity < needed) {
            if (capacity > 0x7FFFFFFFu) {
                capacity = needed;
                break;
            }
            capacity *= 2u;
        }
        uint8_t *replacement = (uint8_t *)realloc(buffer->bytes, capacity);
        if (!replacement) return 0;
        buffer->bytes = replacement;
        buffer->capacity = capacity;
    }
    memcpy(buffer->bytes + buffer->length, bytes, length);
    buffer->length = needed;
    return 1;
}

unsigned int OGProxyBufferConsume(OGProxyBuffer *buffer, unsigned int length)
{
    if (!buffer) return 0;
    unsigned int result = 0;
    if (buffer->length > length) {
        memmove(buffer->bytes, buffer->bytes + length, buffer->length - length);
        result = buffer->length - length;
    }
    buffer->length = result;
    return result;
}

int OGProxyBufferFree(OGProxyBuffer *buffer)
{
    if (!buffer) return 0;
    free(buffer->bytes);
    buffer->bytes = NULL;
    buffer->length = 0;
    buffer->capacity = 0;
    return 0;
}

int OGProxyWriteAddress(uint8_t *buffer, unsigned int capacity, const char *host,
                        uint16_t port, int includePort, uint8_t ipv4Type,
                        uint8_t domainType, uint8_t ipv6Type)
{
    if (!buffer || !host || capacity <= 0x112u) return 0;
    size_t hostLength = strlen(host);
    int offset = 0;
    if (includePort) {
        buffer[0] = (uint8_t)(port >> 8);
        buffer[1] = (uint8_t)port;
        offset = 2;
    }
    uint8_t address[16];
    if (inet_pton(AF_INET, host, address) == 1) {
        buffer[offset] = ipv4Type;
        memcpy(buffer + offset + 1, address, 4);
        int result = offset + 5;
        if (!includePort) {
            buffer[result] = (uint8_t)(port >> 8);
            buffer[result + 1] = (uint8_t)port;
            result += 2;
        }
        return result;
    }
    if (inet_pton(AF_INET6, host, address) == 1) {
        buffer[offset] = ipv6Type;
        memcpy(buffer + offset + 1, address, 16);
        int result = offset + 17;
        if (!includePort) {
            buffer[result] = (uint8_t)(port >> 8);
            buffer[result + 1] = (uint8_t)port;
            result += 2;
        }
        return result;
    }
    if (hostLength == 0 || hostLength > 255) return 0;
    if ((unsigned int)(offset + 2 + hostLength + (includePort ? 0 : 2)) > capacity) return 0;
    buffer[offset] = domainType;
    buffer[offset + 1] = (uint8_t)hostLength;
    memcpy(buffer + offset + 2, host, hostLength);
    int result = offset + 2 + (int)hostLength;
    if (!includePort) {
        buffer[result] = (uint8_t)(port >> 8);
        buffer[result + 1] = (uint8_t)port;
        result += 2;
    }
    return result;
}

static void randomBytes(uint8_t *bytes, size_t length)
{
    size_t offset = 0;
    while (offset < length) {
        uint32_t value = arc4random();
        size_t take = length - offset;
        if (take > sizeof(value)) take = sizeof(value);
        memcpy(bytes + offset, &value, take);
        offset += take;
    }
}

static int appendEncrypted(OGProxyBuffer *output, const OGSSAEADContext *context,
                           uint8_t *nonce, const uint8_t *aad, size_t aadLength,
                           const uint8_t *plain, size_t plainLength)
{
    size_t cipherLength = plainLength + 16;
    uint8_t *cipher = (uint8_t *)malloc(cipherLength ? cipherLength : 1);
    if (!cipher) return 0;
    int ok = OGSSAEADSeal(context, nonce, aad, aadLength, plain, plainLength, cipher);
    if (ok) incrementNonce(nonce, context->nonceLen);
    if (ok) ok = OGProxyBufferAppend(output, cipher, cipherLength);
    free(cipher);
    return ok;
}

static int ssBuildHeader(OGProxyCodec *codec, const uint8_t *payload,
                         size_t payloadLength, size_t *consumed, OGProxyBuffer *output)
{
    *consumed = 0;
    uint8_t address[320];
    int addressLength = OGProxyWriteAddress(address, sizeof(address), codec->host,
                                            codec->port, 0, 1, 3, 4);
    if (addressLength == 0) return 0;
    int keyLength = codec->keyMaterial.keyLen;
    if (keyLength != 16 && keyLength != 32) return 0;
    randomBytes(codec->requestSalt, (size_t)keyLength);
    OGSSContextInit(codec->options.method, &codec->keyMaterial,
                    codec->requestSalt, (size_t)keyLength, &codec->writeContext);
    memset(codec->writeNonce, 0, sizeof(codec->writeNonce));
    if (!OGProxyBufferAppend(output, codec->requestSalt, (size_t)keyLength)) return 0;
    if (codec->keyMaterial.is2022 && codec->keyMaterial.count >= 2) {
        for (int i = 0; i + 1 < codec->keyMaterial.count && i < OGSS_MAX_KEYS - 1; i++) {
            uint8_t input[64];
            memcpy(input, codec->keyMaterial.keys[i], (size_t)keyLength);
            memcpy(input + keyLength, codec->requestSalt, (size_t)keyLength);
            uint8_t subkey[32];
            if (!OGProxyBlake3DeriveKey("shadowsocks 2022 identity subkey", input,
                                        (size_t)keyLength * 2, subkey, (size_t)keyLength)) {
                return 0;
            }
            uint8_t encrypted[16];
            OGProxyAESECBEncrypt(subkey, keyLength, codec->keyMaterial.salts[i + 1], encrypted);
            if (!OGProxyBufferAppend(output, encrypted, sizeof(encrypted))) return 0;
        }
    }
    if (codec->keyMaterial.is2022) {
        size_t paddingLength = 0;
        if ((payloadLength >> 2) <= 0xE0u) paddingLength = (arc4random() % 900u) + 1u;
        size_t maximum = 16381u;
        if ((size_t)addressLength + paddingLength <= maximum) {
            maximum -= (size_t)addressLength + paddingLength;
        } else {
            maximum = 0;
        }
        size_t take = payloadLength < maximum ? payloadLength : maximum;
        size_t chunkLength = (size_t)addressLength + 2u + paddingLength + take;
        uint8_t *plain = (uint8_t *)malloc(chunkLength ? chunkLength : 1);
        if (!plain) return 0;
        memcpy(plain, address, (size_t)addressLength);
        plain[addressLength] = (uint8_t)(paddingLength >> 8);
        plain[addressLength + 1] = (uint8_t)paddingLength;
        if (paddingLength) randomBytes(plain + addressLength + 2, paddingLength);
        if (take && payload) memcpy(plain + addressLength + 2 + paddingLength, payload, take);
        uint8_t header[11];
        memset(header, 0, sizeof(header));
        uint64_t now = (uint64_t)time(NULL);
        for (int i = 0; i < 8; i++) header[1 + i] = (uint8_t)(now >> (56 - 8 * i));
        header[9] = (uint8_t)(paddingLength >> 8);
        header[10] = (uint8_t)paddingLength;
        int ok = appendEncrypted(output, &codec->writeContext, codec->writeNonce,
                                 NULL, 0, header, sizeof(header));
        if (ok) ok = appendEncrypted(output, &codec->writeContext, codec->writeNonce,
                                     NULL, 0, plain, chunkLength);
        free(plain);
        if (!ok) return 0;
        *consumed = take;
        return 1;
    }
    uint8_t lengthBytes[2] = {(uint8_t)(addressLength >> 8), (uint8_t)addressLength};
    if (!appendEncrypted(output, &codec->writeContext, codec->writeNonce,
                         NULL, 0, lengthBytes, sizeof(lengthBytes))) return 0;
    if (!appendEncrypted(output, &codec->writeContext, codec->writeNonce,
                         NULL, 0, address, (size_t)addressLength)) return 0;
    return 1;
}

static int ssEncodeChunks(OGProxyCodec *codec, const uint8_t *bytes, size_t length,
                          OGProxyBuffer *output)
{
    while (length > 0) {
        size_t chunk = length > 0x3FFFu ? 0x3FFFu : length;
        uint8_t lengthBytes[2] = {(uint8_t)(chunk >> 8), (uint8_t)chunk};
        if (!appendEncrypted(output, &codec->writeContext, codec->writeNonce,
                             NULL, 0, lengthBytes, sizeof(lengthBytes))) return 0;
        if (!appendEncrypted(output, &codec->writeContext, codec->writeNonce,
                             NULL, 0, bytes, chunk)) return 0;
        bytes += chunk;
        length -= chunk;
    }
    return 1;
}

static int trojanEncodeHeader(OGProxyCodec *codec, OGProxyBuffer *output)
{
    char hex[57];
    if (!OGProxySHA224Hex(codec->options.password, hex)) return 0;
    uint8_t address[320];
    int addressLength = OGProxyWriteAddress(address, sizeof(address), codec->host,
                                            codec->port, 0, 1, 3, 4);
    if (addressLength == 0) return 0;
    uint8_t header[400];
    size_t headerLength = 0;
    memcpy(header, hex, 56);
    headerLength = 56;
    header[headerLength++] = 13;
    header[headerLength++] = 10;
    header[headerLength++] = codec->udpMode ? 3 : 1;
    memcpy(header + headerLength, address, (size_t)addressLength);
    headerLength += (size_t)addressLength;
    header[headerLength++] = 13;
    header[headerLength++] = 10;
    return OGProxyBufferAppend(output, header, headerLength);
}

static void vmessContextInit(int security, const uint8_t random[16], OGSSAEADContext *context)
{
    memset(context, 0, sizeof(*context));
    context->nonceLen = 12;
    if (security == 4) {
        context->type = 2;
        context->keyLen = 32;
        MD5(random, 16, context->key);
        MD5(context->key, 16, context->key + 16);
    } else {
        context->type = 1;
        context->keyLen = 16;
        memcpy(context->key, random, 16);
    }
}

static int vmessEncodeHeader(OGProxyCodec *codec, OGProxyBuffer *output)
{
    uint8_t uuidAndName[52];
    memcpy(uuidAndName, codec->options.uuid, 16);
    memcpy(uuidAndName + 16, "c48619fe-8f02-49e0-b9e9-edf763e17e21", 36);
    uint8_t commandKey[16];
    MD5(uuidAndName, sizeof(uuidAndName), commandKey);

    uint32_t randomValue = arc4random();
    uint8_t padding = (uint8_t)(randomValue & 0x0Fu);
    int security = codec->options.vmessSecurity;
    uint8_t securityByte = 0;
    if (security == 5) securityByte = 5;
    else if (security == 3 || security == 4) securityByte = 13;
    int effectiveSecurity = security == 6 ? 5 : security;

    uint8_t header[512];
    memset(header, 0, sizeof(header));
    header[0] = 1;
    memcpy(header + 1, codec->vmessRandom2, 16);
    memcpy(header + 17, codec->vmessRandom1, 16);
    header[33] = codec->vmessResponseByte;
    header[34] = securityByte;
    header[35] = (uint8_t)(effectiveSecurity | (int)(padding << 4));
    header[36] = 0;
    header[37] = codec->udpMode ? 2 : 1;
    int addressLength = OGProxyWriteAddress(header + 38, sizeof(header) - 38,
                                            codec->host, codec->port, 1, 1, 2, 3);
    if (addressLength == 0) return 0;
    size_t headerLength = 38u + (size_t)addressLength;
    if (padding) randomBytes(header + headerLength, padding);
    headerLength += padding;
    uint32_t checksum = fnv1a(header, headerLength);
    header[headerLength++] = (uint8_t)(checksum >> 24);
    header[headerLength++] = (uint8_t)(checksum >> 16);
    header[headerLength++] = (uint8_t)(checksum >> 8);
    header[headerLength++] = (uint8_t)checksum;
    if (headerLength > 512) return 0;

    uint8_t timestampBlock[16];
    uint64_t now = (uint64_t)time(NULL);
    for (int i = 0; i < 8; i++) timestampBlock[i] = (uint8_t)(now >> (56 - 8 * i));
    uint32_t random32 = arc4random();
    memcpy(timestampBlock + 8, &random32, 4);
    uint32_t crc = crc32Value(timestampBlock, 12);
    timestampBlock[12] = (uint8_t)(crc >> 24);
    timestampBlock[13] = (uint8_t)(crc >> 16);
    timestampBlock[14] = (uint8_t)(crc >> 8);
    timestampBlock[15] = (uint8_t)crc;

    const char *authLabels[1] = {"AES Auth ID Encryption"};
    size_t authLabelLengths[1] = {22};
    uint8_t authKey[32];
    OGProxyKDF(commandKey, sizeof(commandKey), authLabels, authLabelLengths, 1, authKey);
    uint8_t authID[16];
    OGProxyAESECBEncrypt(authKey, 16, timestampBlock, authID);

    uint8_t random8[8];
    randomBytes(random8, sizeof(random8));
    uint8_t ciphertext[64];

    const char *lengthLabels[3] = {"VMess Header AEAD Key_Length", (const char *)authID, (const char *)random8};
    size_t lengthLabelLengths[3] = {28, 16, 8};
    uint8_t lengthKey[32];
    OGProxyKDF(commandKey, sizeof(commandKey), lengthLabels, lengthLabelLengths, 3, lengthKey);
    const char *lengthNonceLabels[3] = {"VMess Header AEAD Nonce_Length", (const char *)authID, (const char *)random8};
    size_t lengthNonceLabelLengths[3] = {30, 16, 8};
    uint8_t lengthNonce[32];
    OGProxyKDF(commandKey, sizeof(commandKey), lengthNonceLabels, lengthNonceLabelLengths, 3, lengthNonce);
    uint8_t lengthPlain[2] = {(uint8_t)(headerLength >> 8), (uint8_t)headerLength};
    if (!OGProxyAEADSeal(1, lengthKey, 16, lengthNonce, authID, 16,
                         lengthPlain, 2, ciphertext)) return 0;
    uint8_t encryptedLength[18];
    memcpy(encryptedLength, ciphertext, 18);

    const char *headerLabels[3] = {"VMess Header AEAD Key", (const char *)authID, (const char *)random8};
    size_t headerLabelLengths[3] = {21, 16, 8};
    uint8_t headerKey[32];
    OGProxyKDF(commandKey, sizeof(commandKey), headerLabels, headerLabelLengths, 3, headerKey);
    const char *headerNonceLabels[3] = {"VMess Header AEAD Nonce", (const char *)authID, (const char *)random8};
    size_t headerNonceLabelLengths[3] = {23, 16, 8};
    uint8_t headerNonce[32];
    OGProxyKDF(commandKey, sizeof(commandKey), headerNonceLabels, headerNonceLabelLengths, 3, headerNonce);

    uint8_t *encryptedHeader = (uint8_t *)malloc(headerLength + 16);
    if (!encryptedHeader) return 0;
    int ok = OGProxyAEADSeal(1, headerKey, 16, headerNonce, authID, 16,
                             header, headerLength, encryptedHeader);
    if (ok) {
        ok = OGProxyBufferAppend(output, authID, 16) &&
             OGProxyBufferAppend(output, encryptedLength, 18) &&
             OGProxyBufferAppend(output, random8, 8) &&
             OGProxyBufferAppend(output, encryptedHeader, headerLength + 16);
    }
    free(encryptedHeader);
    return ok;
}

static int vmessEncodePayload(OGProxyCodec *codec, const uint8_t *bytes, size_t length,
                              OGProxyBuffer *output)
{
    int security = codec->options.vmessSecurity;
    if (security == 6) {
        return OGProxyBufferAppend(output, bytes, length);
    }
    if (security == 5) {
        uint16_t mask = OGProxySHAKE128Next16(&codec->vmessWriteShake);
        uint8_t lengthBytes[2] = {(uint8_t)((length >> 8) ^ (mask >> 8)),
                                  (uint8_t)((length & 0xFF) ^ (mask & 0xFF))};
        return OGProxyBufferAppend(output, lengthBytes, 2) &&
               OGProxyBufferAppend(output, bytes, length);
    }
    uint16_t paddingMask = OGProxySHAKE128Next16(&codec->vmessWriteShake);
    uint16_t lengthMask = OGProxySHAKE128Next16(&codec->vmessWriteShake);
    size_t padding = paddingMask & 0x3Fu;
    size_t paddedLength = length + padding + 16;
    if (paddedLength > 0xFFFFu) return 0;
    uint8_t lengthBytes[2] = {(uint8_t)((((uint16_t)paddedLength) >> 8) ^ (lengthMask >> 8)),
                              (uint8_t)(((((uint16_t)paddedLength) & 0xFF) ^ (lengthMask & 0xFF)))};
    uint8_t nonce[12];
    nonce[0] = (uint8_t)(codec->vmessWriteCounter >> 8);
    nonce[1] = (uint8_t)codec->vmessWriteCounter;
    memcpy(nonce + 2, codec->vmessRandom2 + 2, 10);
    codec->vmessWriteCounter++;
    uint8_t *cipher = (uint8_t *)malloc(length + 16);
    if (!cipher) return 0;
    int ok = OGProxyAEADSeal(codec->vmessWriteContext.type,
                             codec->vmessWriteContext.key,
                             (size_t)codec->vmessWriteContext.keyLen,
                             nonce, NULL, 0, bytes, length, cipher);
    if (ok) {
        uint8_t padBytes[64];
        if (padding) randomBytes(padBytes, padding);
        ok = OGProxyBufferAppend(output, lengthBytes, 2) &&
             OGProxyBufferAppend(output, cipher, length + 16) &&
             (padding == 0 || OGProxyBufferAppend(output, padBytes, padding));
    }
    free(cipher);
    return ok;
}

static int encodeUdpDatagrams(OGProxyCodec *codec, OGProxyBuffer *output)
{
    while (codec->udpInput.length >= 2) {
        uint8_t *bytes = codec->udpInput.bytes;
        size_t length = ((size_t)bytes[0] << 8) | bytes[1];
        if (codec->udpInput.length < length + 2) break;
        if (codec->options.kind == 3) {
            if (!vmessEncodePayload(codec, bytes + 2, length, output)) return 0;
        } else {
            uint8_t address[320];
            int addressLength = OGProxyWriteAddress(address, sizeof(address), codec->host,
                                                    codec->port, 0, 1, 3, 4);
            if (addressLength == 0) return 0;
            uint8_t datagram[4];
            datagram[0] = bytes[0];
            datagram[1] = bytes[1];
            datagram[2] = 13;
            datagram[3] = 10;
            if (!OGProxyBufferAppend(output, address, (size_t)addressLength) ||
                !OGProxyBufferAppend(output, datagram, sizeof(datagram)) ||
                !OGProxyBufferAppend(output, bytes + 2, length)) return 0;
        }
        OGProxyBufferConsume(&codec->udpInput, (unsigned int)(length + 2));
    }
    return 1;
}

OGProxyCodec *OGProxyCodecCreate(const OGProxyOptions *options, int udpMode,
                                 const char *host, uint16_t port)
{
    if (!options || !host) return NULL;
    size_t hostLength = strlen(host);
    if (hostLength == 0 || hostLength > 255) return NULL;
    if (options->kind == 2 && udpMode != 0) return NULL;
    if (options->kind < 1 || options->kind > 3) return NULL;
    OGProxyCodec *codec = (OGProxyCodec *)calloc(1, sizeof(*codec));
    if (!codec) return NULL;
    memcpy(&codec->options, options, sizeof(codec->options));
    codec->udpMode = udpMode ? 1 : 0;
    memcpy(codec->host, host, hostLength + 1);
    codec->port = port;
    if (options->kind == 2) {
        if (!OGSSValidateOptions(options, &codec->keyMaterial)) {
            free(codec);
            return NULL;
        }
    } else if (options->kind == 3) {
        randomBytes(codec->vmessRandom1, 16);
        randomBytes(codec->vmessRandom2, 16);
        codec->vmessResponseByte = (uint8_t)arc4random();
        uint8_t digest[32];
        SHA256(codec->vmessRandom1, 16, digest);
        memcpy(codec->vmessSha1, digest, 16);
        SHA256(codec->vmessRandom2, 16, digest);
        memcpy(codec->vmessSha2, digest, 16);
        vmessContextInit(options->vmessSecurity, codec->vmessRandom1,
                         &codec->vmessWriteContext);
        vmessContextInit(options->vmessSecurity, codec->vmessRandom2,
                         &codec->vmessReadContext);
        OGProxySHAKE128Init(&codec->vmessWriteShake, codec->vmessRandom2);
        OGProxySHAKE128Init(&codec->vmessReadShake, codec->vmessSha2);
        codec->vmessWriteCounter = 0;
        codec->vmessReadCounter = 0;
    }
    return codec;
}

void OGProxyCodecDestroy(OGProxyCodec *codec)
{
    if (!codec) return;
    OGProxyBufferFree(&codec->input);
    OGProxyBufferFree(&codec->udpInput);
    OGProxyWipe(codec, sizeof(*codec));
    free(codec);
}

int OGProxyCodecEnded(const OGProxyCodec *codec)
{
    return codec ? codec->ended : 0;
}

int OGProxyCodecEncode(OGProxyCodec *codec, const void *bytes, size_t length,
                       OGProxyBuffer *output)
{
    if (!codec || !output || (!bytes && length)) return 0;
    if (!codec->headerSent) {
        size_t consumed = 0;
        if (codec->options.kind == 1) {
            if (!trojanEncodeHeader(codec, output)) return 0;
        } else if (codec->options.kind == 2) {
            if (!ssBuildHeader(codec, (const uint8_t *)bytes, length, &consumed, output)) return 0;
        } else {
            if (!vmessEncodeHeader(codec, output)) return 0;
        }
        codec->headerSent = 1;
        if (consumed) {
            bytes = (const uint8_t *)bytes + consumed;
            length -= consumed;
        }
    }
    if (codec->options.kind == 1) {
        if (!codec->udpMode) {
            return length == 0 || OGProxyBufferAppend(output, bytes, length);
        }
        if (length && !OGProxyBufferAppend(&codec->udpInput, bytes, length)) return 0;
        return encodeUdpDatagrams(codec, output);
    }
    if (codec->options.kind == 2) {
        return ssEncodeChunks(codec, (const uint8_t *)bytes, length, output);
    }
    if (!codec->udpMode) {
        while (length > 0) {
            size_t chunk = length > 8000u ? 8000u : length;
            if (!vmessEncodePayload(codec, (const uint8_t *)bytes, chunk, output)) return 0;
            bytes = (const uint8_t *)bytes + chunk;
            length -= chunk;
        }
        return 1;
    }
    if (length && !OGProxyBufferAppend(&codec->udpInput, bytes, length)) return 0;
    return encodeUdpDatagrams(codec, output);
}

static int ssDecode(OGProxyCodec *codec, OGProxyBuffer *output)
{
    int keyLength = codec->keyMaterial.keyLen;
    int is2022 = codec->keyMaterial.is2022;
    for (;;) {
        if (codec->ssState == 0) {
            if (codec->input.length < (unsigned int)keyLength) return 1;
            uint8_t salt[32];
            memcpy(salt, codec->input.bytes, (size_t)keyLength);
            OGProxyBufferConsume(&codec->input, (unsigned int)keyLength);
            OGSSContextInit(codec->options.method, &codec->keyMaterial,
                            salt, (size_t)keyLength, &codec->readContext);
            memset(codec->readNonce, 0, sizeof(codec->readNonce));
            codec->ssState = is2022 ? 1 : 3;
        }
        if (codec->ssState == 1) {
            size_t cipherLength = (size_t)keyLength + 27u;
            if (codec->input.length < cipherLength) return 1;
            uint8_t plain[64];
            if (!OGSSAEADOpen(&codec->readContext, codec->readNonce, NULL, 0,
                              codec->input.bytes, cipherLength, plain)) {
                return 0;
            }
            incrementNonce(codec->readNonce, codec->readContext.nonceLen);
            if (plain[0] != 1) return 0;
            uint64_t timestamp = readBigEndian64(plain + 1);
            if (!withinThirtySeconds(timestamp)) return 0;
            if (memcmp(plain + 9, codec->requestSalt, (size_t)keyLength) != 0) return 0;
            int payloadLength = ((int)plain[9 + keyLength] << 8) |
                                plain[10 + keyLength];
            OGProxyBufferConsume(&codec->input, (unsigned int)cipherLength);
            codec->ssChunkLength = payloadLength;
            codec->ssState = 2;
        }
        if (codec->ssState == 2) {
            size_t cipherLength = (size_t)codec->ssChunkLength + 16u;
            if (codec->input.length < cipherLength) return 1;
            if (codec->ssChunkLength > 0) {
                uint8_t *plain = (uint8_t *)malloc((size_t)codec->ssChunkLength);
                if (!plain) return 0;
                int ok = OGSSAEADOpen(&codec->readContext, codec->readNonce, NULL, 0,
                                      codec->input.bytes, cipherLength, plain);
                if (ok) incrementNonce(codec->readNonce, codec->readContext.nonceLen);
                if (ok) ok = OGProxyBufferAppend(output, plain, (size_t)codec->ssChunkLength);
                free(plain);
                if (!ok) return 0;
            } else {
                uint8_t plain[1];
                if (!OGSSAEADOpen(&codec->readContext, codec->readNonce, NULL, 0,
                                  codec->input.bytes, cipherLength, plain)) return 0;
                incrementNonce(codec->readNonce, codec->readContext.nonceLen);
            }
            OGProxyBufferConsume(&codec->input, (unsigned int)cipherLength);
            codec->ssState = 3;
        }
        if (codec->ssState == 3) {
            if (!codec->ssChunkKnown) {
                if (codec->input.length < 18) return 1;
                uint8_t lengthPlain[2];
                if (!OGSSAEADOpen(&codec->readContext, codec->readNonce, NULL, 0,
                                  codec->input.bytes, 18, lengthPlain)) return 0;
                incrementNonce(codec->readNonce, codec->readContext.nonceLen);
                OGProxyBufferConsume(&codec->input, 18);
                int length = ((int)lengthPlain[0] << 8) | lengthPlain[1];
                int maximum = is2022 ? 0xFFFF : 0x3FFF;
                if (length > maximum) return 0;
                codec->ssChunkLength = length;
                codec->ssChunkKnown = 1;
            }
            size_t cipherLength = (size_t)codec->ssChunkLength + 16u;
            if (codec->input.length < cipherLength) return 1;
            if (codec->ssChunkLength > 0) {
                uint8_t *plain = (uint8_t *)malloc((size_t)codec->ssChunkLength);
                if (!plain) return 0;
                int ok = OGSSAEADOpen(&codec->readContext, codec->readNonce, NULL, 0,
                                      codec->input.bytes, cipherLength, plain);
                if (ok) incrementNonce(codec->readNonce, codec->readContext.nonceLen);
                if (ok) ok = OGProxyBufferAppend(output, plain, (size_t)codec->ssChunkLength);
                free(plain);
                if (!ok) return 0;
            } else {
                uint8_t plain[1];
                if (!OGSSAEADOpen(&codec->readContext, codec->readNonce, NULL, 0,
                                  codec->input.bytes, cipherLength, plain)) return 0;
                incrementNonce(codec->readNonce, codec->readContext.nonceLen);
            }
            OGProxyBufferConsume(&codec->input, (unsigned int)cipherLength);
            codec->ssChunkKnown = 0;
        }
    }
}

static int vmessDecodeResponseHeader(OGProxyCodec *codec)
{
    if (codec->input.length < 18) return 1;
    const char *lenKeyLabels[1] = {"AEAD Resp Header Len Key"};
    size_t lenKeyLengths[1] = {24};
    const char *lenIVLabels[1] = {"AEAD Resp Header Len IV"};
    size_t lenIVLengths[1] = {23};
    uint8_t key[32], nonce[32];
    OGProxyKDF(codec->vmessSha1, 16, lenKeyLabels, lenKeyLengths, 1, key);
    OGProxyKDF(codec->vmessSha1, 16, lenIVLabels, lenIVLengths, 1, nonce);
    uint8_t lengthPlain[2];
    if (!OGProxyAEADOpen(1, key, 16, nonce, NULL, 0, codec->input.bytes, 18, lengthPlain))
        return 0;
    int headerLength = ((int)lengthPlain[0] << 8) | lengthPlain[1];
    if (headerLength < 4) return 0;
    size_t total = (size_t)headerLength + 34u;
    if (codec->input.length < total) return 1;
    const char *keyLabels[1] = {"AEAD Resp Header Key"};
    size_t keyLengths[1] = {20};
    const char *ivLabels[1] = {"AEAD Resp Header IV"};
    size_t ivLengths[1] = {19};
    OGProxyKDF(codec->vmessSha1, 16, keyLabels, keyLengths, 1, key);
    OGProxyKDF(codec->vmessSha1, 16, ivLabels, ivLengths, 1, nonce);
    uint8_t *plain = (uint8_t *)malloc((size_t)headerLength);
    if (!plain) return 0;
    int ok = OGProxyAEADOpen(1, key, 16, nonce, NULL, 0, codec->input.bytes + 18,
                             (size_t)headerLength + 16, plain);
    if (ok && plain[0] != codec->vmessResponseByte) ok = 0;
    free(plain);
    if (!ok) return 0;
    OGProxyBufferConsume(&codec->input, (unsigned int)total);
    codec->responseHeaderDone = 1;
    return 1;
}

static int vmessDecodeBody(OGProxyCodec *codec, OGProxyBuffer *output)
{
    int security = codec->options.vmessSecurity;
    if (security == 6) {
        if (codec->udpMode) {
            codec->input.length = 0;
            return 0;
        }
        int ok = OGProxyBufferAppend(output, codec->input.bytes, codec->input.length);
        codec->input.length = 0;
        return ok;
    }
    if (security == 5) {
        for (;;) {
            if (!codec->vmessBodyLengthKnown) {
                if (codec->input.length < 2) return 1;
                uint16_t mask = OGProxySHAKE128Next16(&codec->vmessReadShake);
                int length = (((int)codec->input.bytes[0] << 8) | codec->input.bytes[1]) ^ mask;
                OGProxyBufferConsume(&codec->input, 2);
                codec->vmessChunkLength = length;
                codec->vmessBodyLengthKnown = 1;
                if (length == 0) {
                    codec->ended = 1;
                    return 1;
                }
            }
            if (codec->input.length < (unsigned int)codec->vmessChunkLength) return 1;
            if (codec->udpMode) {
                uint8_t lengthBytes[2] = {(uint8_t)(codec->vmessChunkLength >> 8),
                                          (uint8_t)codec->vmessChunkLength};
                if (!OGProxyBufferAppend(output, lengthBytes, 2)) return 0;
            }
            if (!OGProxyBufferAppend(output, codec->input.bytes,
                                     (size_t)codec->vmessChunkLength)) return 0;
            OGProxyBufferConsume(&codec->input, (unsigned int)codec->vmessChunkLength);
            codec->vmessBodyLengthKnown = 0;
        }
    }
    for (;;) {
        if (!codec->vmessBodyLengthKnown) {
            if (codec->input.length < 2) return 1;
            uint16_t paddingMask = OGProxySHAKE128Next16(&codec->vmessReadShake);
            uint16_t lengthMask = OGProxySHAKE128Next16(&codec->vmessReadShake);
            int length = (((int)codec->input.bytes[0] << 8) | codec->input.bytes[1]) ^ lengthMask;
            if (length < (int)(paddingMask & 0x3Fu) + 16) return 0;
            OGProxyBufferConsume(&codec->input, 2);
            codec->vmessChunkLength = length;
            codec->vmessPadding = paddingMask & 0x3F;
            codec->vmessBodyLengthKnown = 1;
        }
        if (codec->input.length < (unsigned int)codec->vmessChunkLength) return 1;
        int cipherLength = codec->vmessChunkLength - codec->vmessPadding;
        if (cipherLength == 16) {
            codec->ended = 1;
            OGProxyBufferConsume(&codec->input, (unsigned int)codec->vmessChunkLength);
            codec->vmessBodyLengthKnown = 0;
            return 1;
        }
        uint8_t nonce[12];
        nonce[0] = (uint8_t)(codec->vmessReadCounter >> 8);
        nonce[1] = (uint8_t)codec->vmessReadCounter;
        memcpy(nonce + 2, codec->vmessSha2 + 2, 10);
        codec->vmessReadCounter++;
        size_t plainLength = (size_t)cipherLength - 16u;
        uint8_t *plain = (uint8_t *)malloc(plainLength ? plainLength : 1);
        if (!plain) return 0;
        int ok = OGProxyAEADOpen(codec->vmessReadContext.type,
                                 codec->vmessReadContext.key,
                                 (size_t)codec->vmessReadContext.keyLen,
                                 nonce, NULL, 0, codec->input.bytes,
                                 (size_t)cipherLength, plain);
        if (ok && codec->udpMode) {
            uint8_t lengthBytes[2] = {(uint8_t)(plainLength >> 8), (uint8_t)plainLength};
            ok = OGProxyBufferAppend(output, lengthBytes, 2);
        }
        if (ok) ok = OGProxyBufferAppend(output, plain, plainLength);
        free(plain);
        if (!ok) return 0;
        OGProxyBufferConsume(&codec->input, (unsigned int)codec->vmessChunkLength);
        codec->vmessBodyLengthKnown = 0;
    }
}

static int vmessDecode(OGProxyCodec *codec, OGProxyBuffer *output)
{
    if (!codec->responseHeaderDone) {
        int result = vmessDecodeResponseHeader(codec);
        if (result != 1) return result;
        if (!codec->responseHeaderDone) return 1;
    }
    return vmessDecodeBody(codec, output);
}

static int trojanDecodeUdp(OGProxyCodec *codec, OGProxyBuffer *output)
{
    for (;;) {
        if (codec->input.length == 0) return 1;
        uint8_t *bytes = codec->input.bytes;
        size_t available = codec->input.length;
        uint8_t type = bytes[0];
        size_t addressLength = 0;
        if (type == 4) {
            addressLength = 19;
            if (available < addressLength) return 1;
        } else if (type == 3) {
            if (available < 2) return 1;
            addressLength = (size_t)bytes[1] + 4u;
            if (available < addressLength) return 1;
        } else if (type == 1) {
            addressLength = 7;
            if (available < addressLength) return 1;
        } else {
            return 0;
        }
        if (available < addressLength + 4u) return 1;
        if (bytes[addressLength + 2] != 13 || bytes[addressLength + 3] != 10) return 0;
        size_t length = ((size_t)bytes[addressLength] << 8) | bytes[addressLength + 1];
        size_t total = addressLength + 4u + length;
        if (available < total) return 1;
        if (!OGProxyBufferAppend(output, bytes + addressLength, 2)) return 0;
        if (length && !OGProxyBufferAppend(output, bytes + addressLength + 4u, length)) return 0;
        OGProxyBufferConsume(&codec->input, (unsigned int)total);
    }
}

int OGProxyCodecDecode(OGProxyCodec *codec, const void *bytes, size_t length,
                       OGProxyBuffer *output)
{
    if (!codec || !output || (!bytes && length)) return 0;
    if (length && !OGProxyBufferAppend(&codec->input, bytes, length)) return 0;
    if (codec->options.kind == 1 && !codec->udpMode) {
        int ok = OGProxyBufferAppend(output, codec->input.bytes, codec->input.length);
        codec->input.length = 0;
        return ok;
    }
    if (codec->options.kind == 1) return trojanDecodeUdp(codec, output);
    if (codec->options.kind == 2) return ssDecode(codec, output);
    return vmessDecode(codec, output);
}

static int proxyWaitReadable(const OGProxyIO *io)
{
    if (!io || !io->descriptor) return 0;
    int descriptor = io->descriptor(io->context);
    if (descriptor < 0) return 0;
    struct pollfd entry;
    entry.fd = descriptor;
    entry.events = POLLIN;
    entry.revents = 0;
    return poll(&entry, 1, 20000) >= 1;
}

static int proxyReadExact(const OGProxyIO *io, uint8_t *bytes, size_t length)
{
    if (!io || !io->read) return 0;
    size_t offset = 0;
    while (offset < length) {
        ssize_t count = io->read(io->context, bytes + offset, length - offset);
        if (count == -2) {
            if (!io->ready || io->ready(io->context) == 0) {
                if (!proxyWaitReadable(io)) return 0;
            }
            continue;
        }
        if (count <= 0) return 0;
        offset += (size_t)count;
    }
    return 1;
}

static int proxyWriteAll(const OGProxyIO *io, const void *bytes, size_t length)
{
    if (!io || !io->write) return 0;
    return io->write(io->context, bytes, length) != 0;
}

int OGProxySOCKSConnect(const OGProxyIO *io, const char *username,
                        const char *password, int udpMode, const char *host,
                        uint16_t port, char *outHost, socklen_t outHostSize,
                        uint16_t *outPort)
{
    if (!io || !io->read || !io->write || !host) return 0;
    const char *user = username ? username : "";
    const char *pass = password ? password : "";
    int hasUser = user[0] != 0;
    uint8_t greeting[4] = {5, (uint8_t)(hasUser ? 2 : 1), 0, 2};
    if (!proxyWriteAll(io, greeting, hasUser ? 4 : 3)) return 0;
    uint8_t reply[2];
    if (!proxyReadExact(io, reply, 2) || reply[0] != 5) return 0;
    if (reply[1] == 2) {
        if (!hasUser) return 0;
        size_t userLength = strlen(user), passLength = strlen(pass);
        if (userLength > 255 || passLength > 255) return 0;
        uint8_t auth[515];
        size_t authLength = 0;
        auth[authLength++] = 1;
        auth[authLength++] = (uint8_t)userLength;
        memcpy(auth + authLength, user, userLength);
        authLength += userLength;
        auth[authLength++] = (uint8_t)passLength;
        memcpy(auth + authLength, pass, passLength);
        authLength += passLength;
        if (!proxyWriteAll(io, auth, authLength)) return 0;
        uint8_t authReply[2];
        if (!proxyReadExact(io, authReply, 2) || authReply[1] != 0) return 0;
    } else if (reply[1] != 0) {
        return 0;
    }
    const char *targetHost = host;
    uint16_t targetPort = port;
    if (udpMode) {
        targetHost = "0.0.0.0";
        targetPort = 0;
    }
    uint8_t request[300];
    request[0] = 5;
    request[1] = udpMode ? 3 : 1;
    request[2] = 0;
    int addressLength = OGProxyWriteAddress(request + 3, sizeof(request) - 3,
                                            targetHost, targetPort, 0, 1, 3, 4);
    if (addressLength == 0) return 0;
    if (!proxyWriteAll(io, request, (size_t)addressLength + 3)) return 0;
    uint8_t header[4];
    if (!proxyReadExact(io, header, 4)) return 0;
    if (header[0] != 5 || header[1] != 0) return 0;
    uint8_t address[18];
    if (header[3] == 1) {
        if (!proxyReadExact(io, address, 6)) return 0;
        if (outHost && outHostSize)
            inet_ntop(AF_INET, address, outHost, outHostSize);
        if (outPort) *outPort = (uint16_t)((address[4] << 8) | address[5]);
    } else if (header[3] == 4) {
        if (!proxyReadExact(io, address, 18)) return 0;
        if (outHost && outHostSize)
            inet_ntop(AF_INET6, address, outHost, outHostSize);
        if (outPort) *outPort = (uint16_t)((address[16] << 8) | address[17]);
    } else if (header[3] == 3) {
        uint8_t domainLength = 0;
        if (!proxyReadExact(io, &domainLength, 1)) return 0;
        uint8_t domain[256];
        if (!proxyReadExact(io, domain, (size_t)domainLength + 2)) return 0;
        if (outHost && outHostSize && (socklen_t)domainLength < outHostSize) {
            memcpy(outHost, domain, domainLength);
            outHost[domainLength] = 0;
        }
        if (outPort) *outPort = (uint16_t)((domain[domainLength] << 8) | domain[domainLength + 1]);
        return 1;
    } else {
        return 0;
    }
    return 1;
}

int OGProxyHTTPConnect(const OGProxyIO *io, const char *username,
                       const char *password, const char *host, uint16_t port)
{
    if (!io || !io->read || !io->write || !host) return 0;
    char request[2100];
    int length;
    if (strchr(host, ':')) {
        length = snprintf(request, sizeof(request),
                          "CONNECT [%s]:%u HTTP/1.1\r\nHost: [%s]:%u\r\n",
                          host, (unsigned)port, host, (unsigned)port);
    } else {
        length = snprintf(request, sizeof(request),
                          "CONNECT %s:%u HTTP/1.1\r\nHost: %s:%u\r\n",
                          host, (unsigned)port, host, (unsigned)port);
    }
    if (length < 0 || length >= (int)sizeof(request)) return 0;
    if (username && username[0]) {
        char credentials[600];
        int credentialsLength = snprintf(credentials, sizeof(credentials), "%s:%s",
                                         username, password ? password : "");
        if (credentialsLength < 0 || credentialsLength >= (int)sizeof(credentials)) return 0;
        unsigned char encoded[800];
        int encodedLength = EVP_EncodeBlock(encoded, (const unsigned char *)credentials,
                                            credentialsLength);
        if (encodedLength < 0) return 0;
        int extra = snprintf(request + length, sizeof(request) - (size_t)length,
                             "Proxy-Authorization: Basic %s\r\n", encoded);
        if (extra < 0 || length + extra >= (int)sizeof(request)) return 0;
        length += extra;
    }
    int extra = snprintf(request + length, sizeof(request) - (size_t)length,
                         "Proxy-Connection: Keep-Alive\r\n\r\n");
    if (extra < 0 || length + extra >= (int)sizeof(request)) return 0;
    length += extra;
    if (!proxyWriteAll(io, request, (size_t)length)) return 0;
    char response[8192];
    size_t responseLength = 0;
    while (responseLength < sizeof(response) - 1) {
        uint8_t byte = 0;
        if (!proxyReadExact(io, &byte, 1)) return 0;
        response[responseLength++] = (char)byte;
        if (responseLength >= 4 &&
            memcmp(response + responseLength - 4, "\r\n\r\n", 4) == 0) break;
    }
    response[responseLength] = 0;
    if (responseLength < 13) return 0;
    if (strncmp(response, "HTTP/1.", 7) != 0) return 0;
    return response[9] == '2';
}
