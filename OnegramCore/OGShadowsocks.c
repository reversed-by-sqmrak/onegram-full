#include "OGShadowsocks.h"
#include "OGProxyInternal.h"

#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <time.h>

struct OGShadowsocksPacketSession {
    OGProxyOptions options;
    OGSSKeyMaterial keyMaterial;
    uint8_t sessionID[8];
    uint64_t counter;
    OGSSAEADContext writeContext;
    OGSSAEADContext readContext;
    uint8_t cachedSession[8];
    int hasCachedSession;
};

int OGShadowsocksMethodFromName(const char *name, int *method)
{
    if (!name || !method) return 0;
    if (strcasecmp(name, "aes-128-gcm") == 0) { *method = 1; return 1; }
    if (strcasecmp(name, "aes-256-gcm") == 0) { *method = 2; return 1; }
    if (strcasecmp(name, "chacha20-ietf-poly1305") == 0 ||
        strcasecmp(name, "chacha20-poly1305") == 0) { *method = 3; return 1; }
    if (strcasecmp(name, "xchacha20-ietf-poly1305") == 0 ||
        strcasecmp(name, "xchacha20-poly1305") == 0) { *method = 4; return 1; }
    if (strcasecmp(name, "2022-blake3-aes-128-gcm") == 0) { *method = 5; return 1; }
    if (strcasecmp(name, "2022-blake3-aes-256-gcm") == 0) { *method = 6; return 1; }
    if (strcasecmp(name, "2022-blake3-chacha20-poly1305") == 0) { *method = 7; return 1; }
    return 0;
}

int OGShadowsocksValidateOptions(void *options)
{
    if (!options) return 0;
    OGSSKeyMaterial material;
    int result = OGSSValidateOptions((const OGProxyOptions *)options, &material);
    OGProxyWipe(&material, sizeof(material));
    return result;
}

static int timestampFresh(const uint8_t *bytes)
{
    uint64_t timestamp = 0;
    for (int i = 0; i < 8; i++) timestamp = (timestamp << 8) | bytes[i];
    uint64_t now = (uint64_t)time(NULL);
    uint64_t difference = now > timestamp ? now - timestamp : timestamp - now;
    return difference <= 30;
}

OGShadowsocksPacketSession *OGShadowsocksPacketSessionCreate(const void *options)
{
    if (!options) return NULL;
    const OGProxyOptions *proxyOptions = (const OGProxyOptions *)options;
    if (proxyOptions->kind != 2) return NULL;
    OGShadowsocksPacketSession *session =
        (OGShadowsocksPacketSession *)calloc(1, sizeof(*session));
    if (!session) return NULL;
    memcpy(&session->options, proxyOptions, sizeof(session->options));
    if (!OGSSValidateOptions(proxyOptions, &session->keyMaterial)) {
        free(session);
        return NULL;
    }
    uint32_t randomA = arc4random();
    uint32_t randomB = arc4random();
    memcpy(session->sessionID, &randomA, 4);
    memcpy(session->sessionID + 4, &randomB, 4);
    if (session->keyMaterial.is2022) {
        if (proxyOptions->method == 7) {
            memset(&session->writeContext, 0, sizeof(session->writeContext));
            session->writeContext.type = 3;
            session->writeContext.keyLen = 32;
            session->writeContext.nonceLen = 24;
            memcpy(session->writeContext.key, session->keyMaterial.keys[0], 32);
            session->readContext = session->writeContext;
        } else {
            OGSSContextInit(proxyOptions->method, &session->keyMaterial,
                            session->sessionID, sizeof(session->sessionID),
                            &session->writeContext);
        }
    }
    return session;
}

void OGShadowsocksPacketSessionDestroy(OGShadowsocksPacketSession *session)
{
    if (!session) return;
    OGProxyWipe(session, sizeof(*session));
    free(session);
}

static const OGSSKeyMaterial *packetMaterial(const OGShadowsocksPacketSession *session)
{
    return &session->keyMaterial;
}

int OGShadowsocksPacketSeal(OGShadowsocksPacketSession *session, const char *host,
                            int port, const void *payload, size_t length,
                            OGProxyBuffer *output)
{
    if (!session || !host || !output || (!payload && length)) return 0;
    if (port < 0 || port > 0xFFFF) return 0;
    uint16_t targetPort = (uint16_t)port;
    if (!session->keyMaterial.is2022) {
        uint8_t address[320];
        int addressLength = OGProxyWriteAddress(address, sizeof(address),
                                                host, targetPort, 0, 1, 3, 4);
        if (addressLength == 0) return 0;
        size_t plainLength = (size_t)addressLength + length;
        uint8_t *addressPayload = (uint8_t *)malloc(plainLength ? plainLength : 1);
        if (!addressPayload) return 0;
        memcpy(addressPayload, address, (size_t)addressLength);
        if (length && payload) memcpy(addressPayload + addressLength, payload, length);
        int keyLength = session->keyMaterial.keyLen;
        uint8_t salt[32];
        if (keyLength > (int)sizeof(salt)) {
            free(addressPayload);
            return 0;
        }
        for (size_t offset = 0; offset < (size_t)keyLength; offset += 4) {
            uint32_t value = arc4random();
            size_t take = (size_t)keyLength - offset;
            if (take > 4) take = 4;
            memcpy(salt + offset, &value, take);
        }
        OGSSAEADContext context;
        OGSSContextInit(session->options.method, packetMaterial(session),
                        salt, (size_t)keyLength, &context);
        uint8_t *cipher = (uint8_t *)malloc(plainLength + 16);
        int ok = 0;
        if (cipher) {
            uint8_t nonce[24];
            memset(nonce, 0, sizeof(nonce));
            ok = OGSSAEADSeal(&context, nonce, NULL, 0,
                              addressPayload, plainLength, cipher);
            if (ok) ok = OGProxyBufferAppend(output, salt, (size_t)keyLength) &&
                         OGProxyBufferAppend(output, cipher, plainLength + 16);
            free(cipher);
        }
        OGProxyWipe(&context, sizeof(context));
        OGProxyWipe(salt, sizeof(salt));
        free(addressPayload);
        return ok;
    }

    uint8_t packetID[16];
    memcpy(packetID, session->sessionID, 8);
    uint64_t currentCounter = session->counter++;
    for (int i = 0; i < 8; i++) packetID[8 + i] = (uint8_t)(currentCounter >> (56 - 8 * i));

    uint8_t address[320];
    int addressLength = OGProxyWriteAddress(address, sizeof(address), host,
                                            targetPort, 0, 1, 3, 4);
    if (addressLength == 0) return 0;
    size_t paddingLength = 0;
    if (targetPort == 53 && length <= 899) {
        paddingLength = (arc4random() % (900u - (uint32_t)length)) + 1u;
    }
    int headerPrefix = session->options.method == 7 ? 16 : 0;
    size_t plainLength = (size_t)headerPrefix + 11u + paddingLength +
                         (size_t)addressLength + length;
    uint8_t *plain = (uint8_t *)malloc(plainLength);
    if (!plain) return 0;
    uint8_t *cursor = plain;
    if (headerPrefix) {
        memcpy(cursor, packetID, 16);
        cursor += 16;
    }
    cursor[0] = 0;
    uint64_t now = (uint64_t)time(NULL);
    for (int i = 0; i < 8; i++) cursor[1 + i] = (uint8_t)(now >> (56 - 8 * i));
    cursor[9] = (uint8_t)(paddingLength >> 8);
    cursor[10] = (uint8_t)paddingLength;
    cursor += 11;
    if (paddingLength) {
        for (size_t offset = 0; offset < paddingLength; offset += 4) {
            uint32_t value = arc4random();
            size_t take = paddingLength - offset;
            if (take > 4) take = 4;
            memcpy(cursor + offset, &value, take);
        }
        cursor += paddingLength;
    }
    memcpy(cursor, address, (size_t)addressLength);
    cursor += addressLength;
    if (length && payload) memcpy(cursor, payload, length);

    int ok = 0;
    if (session->options.method == 7) {
        uint8_t nonce[24];
        for (size_t offset = 0; offset < sizeof(nonce); offset += 4) {
            uint32_t value = arc4random();
            size_t take = sizeof(nonce) - offset;
            if (take > 4) take = 4;
            memcpy(nonce + offset, &value, take);
        }
        uint8_t *cipher = (uint8_t *)malloc(plainLength + 16);
        if (cipher) {
            ok = OGSSAEADSeal(&session->writeContext, nonce, NULL, 0,
                              plain, plainLength, cipher);
            if (ok) ok = OGProxyBufferAppend(output, nonce, sizeof(nonce)) &&
                         OGProxyBufferAppend(output, cipher, plainLength + 16);
            free(cipher);
        }
    } else {
        int keyLength = session->keyMaterial.keyLen;
        uint8_t encryptedPacketID[16];
        OGProxyAESECBEncrypt(session->keyMaterial.keys[0], keyLength,
                             packetID, encryptedPacketID);
        if (OGProxyBufferAppend(output, encryptedPacketID, 16)) {
            ok = 1;
            for (int i = 0; i + 1 < session->keyMaterial.count && i < OGSS_MAX_KEYS - 1; i++) {
                uint8_t block[16];
                for (int j = 0; j < 16; j++) {
                    block[j] = session->keyMaterial.salts[i + 1][j] ^ packetID[j];
                }
                uint8_t encryptedBlock[16];
                OGProxyAESECBEncrypt(session->keyMaterial.keys[i], keyLength,
                                     block, encryptedBlock);
                if (!OGProxyBufferAppend(output, encryptedBlock, 16)) {
                    ok = 0;
                    break;
                }
            }
            if (ok) {
                uint8_t nonce[12];
                memcpy(nonce, packetID + 4, sizeof(nonce));
                uint8_t *cipher = (uint8_t *)malloc(plainLength + 16);
                if (!cipher) {
                    ok = 0;
                } else {
                    ok = OGSSAEADSeal(&session->writeContext, nonce, NULL, 0,
                                      plain, plainLength, cipher);
                    if (ok) ok = OGProxyBufferAppend(output, cipher, plainLength + 16);
                    free(cipher);
                }
            }
        }
    }
    free(plain);
    return ok;
}

static int packetHeaderOpen(OGShadowsocksPacketSession *session, const uint8_t *bytes,
                            size_t length, OGProxyBuffer *output)
{
    if (length < 19 || bytes[0] != 1) return 0;
    if (!timestampFresh(bytes + 1)) return 0;
    if (memcmp(bytes + 9, session->sessionID, 8) != 0) return 0;
    size_t paddingLength = ((size_t)bytes[17] << 8) | bytes[18];
    if (19u + paddingLength > length) return 0;
    const uint8_t *address = bytes + 19 + paddingLength;
    size_t remaining = length - 19 - paddingLength;
    if (remaining == 0) return 0;
    size_t addressLength = 0;
    if (address[0] == 4) {
        addressLength = 19;
        if (remaining < addressLength) return 0;
    } else if (address[0] == 3) {
        if (remaining < 2) return 0;
        addressLength = (size_t)address[1] + 4u;
        if (remaining < addressLength) return 0;
    } else if (address[0] == 1) {
        addressLength = 7;
        if (remaining < addressLength) return 0;
    } else {
        return 0;
    }
    size_t payloadLength = remaining - addressLength;
    if (payloadLength && !OGProxyBufferAppend(output, address + addressLength, payloadLength))
        return 0;
    return 1;
}

int OGShadowsocksPacketOpen(OGShadowsocksPacketSession *session, const void *bytes,
                            unsigned int length, OGProxyBuffer *output)
{
    if (!session || !bytes || !output) return 0;
    const uint8_t *data = (const uint8_t *)bytes;
    if (!session->keyMaterial.is2022) {
        int keyLength = session->keyMaterial.keyLen;
        if (length < (unsigned int)keyLength + 16u) return 0;
        OGSSAEADContext context;
        OGSSContextInit(session->options.method, packetMaterial(session),
                        data, (size_t)keyLength, &context);
        size_t cipherLength = (size_t)length - (size_t)keyLength;
        size_t plainLength = cipherLength - 16u;
        uint8_t *plain = (uint8_t *)malloc(plainLength ? plainLength : 1);
        if (!plain) return 0;
        uint8_t nonce[24];
        memset(nonce, 0, sizeof(nonce));
        int ok = OGSSAEADOpen(&context, nonce, NULL, 0,
                              data + keyLength, cipherLength, plain);
        OGProxyWipe(&context, sizeof(context));
        if (!ok) {
            free(plain);
            return 0;
        }
        if (plainLength == 0) {
            free(plain);
            return 0;
        }
        size_t addressLength = 0;
        if (plain[0] == 4) {
            addressLength = 19;
        } else if (plain[0] == 3) {
            if (plainLength < 2) { free(plain); return 0; }
            addressLength = (size_t)plain[1] + 4u;
        } else if (plain[0] == 1) {
            addressLength = 7;
        } else {
            free(plain);
            return 0;
        }
        if (addressLength > plainLength) {
            free(plain);
            return 0;
        }
        size_t payloadLength = plainLength - addressLength;
        ok = payloadLength == 0 ||
             OGProxyBufferAppend(output, plain + addressLength, payloadLength);
        free(plain);
        return ok;
    }

    if (session->options.method == 7) {
        if (length < 56) return 0;
        size_t cipherLength = (size_t)length - 24u;
        size_t plainLength = cipherLength - 16u;
        uint8_t *plain = (uint8_t *)malloc(plainLength);
        if (!plain) return 0;
        int ok = OGSSAEADOpen(&session->readContext, data, NULL, 0,
                              data + 24, cipherLength, plain);
        if (ok) ok = packetHeaderOpen(session, plain + 16, plainLength - 16u, output);
        free(plain);
        return ok;
    }

    if (length < 32) return 0;
    int keyLength = session->keyMaterial.keyLen;
    int count = session->keyMaterial.count;
    if (count < 1 || count > OGSS_MAX_KEYS) return 0;
    uint8_t packetID[16];
    OGProxyAESECBDecrypt(session->keyMaterial.keys[count - 1], keyLength,
                         data, packetID);
    int reused = session->hasCachedSession &&
                 memcmp(session->cachedSession, packetID, 8) == 0;
    OGSSAEADContext localContext;
    const OGSSAEADContext *context = &session->readContext;
    if (!reused) {
        OGSSContextInit(session->options.method, packetMaterial(session),
                        packetID, 8, &localContext);
        context = &localContext;
    }
    size_t cipherLength = (size_t)length - 16u;
    size_t plainLength = cipherLength - 16u;
    uint8_t *plain = (uint8_t *)malloc(plainLength ? plainLength : 1);
    if (!plain) return 0;
    uint8_t nonce[12];
    memcpy(nonce, packetID + 4, sizeof(nonce));
    int ok = OGSSAEADOpen(context, nonce, NULL, 0,
                          data + 16, cipherLength, plain);
    if (ok) ok = packetHeaderOpen(session, plain, plainLength, output);
    if (ok && !reused) {
        memcpy(session->cachedSession, packetID, 8);
        session->hasCachedSession = 1;
        session->readContext = localContext;
    }
    free(plain);
    OGProxyWipe(&localContext, sizeof(localContext));
    return ok;
}
