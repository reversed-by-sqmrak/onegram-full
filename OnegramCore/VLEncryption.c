#include "VLEncryption.h"
#include "VLBLAKE3.h"
#include "VLESSMLKEM.h"
#include "VLESSEncoding.h"
#include "monocypher.h"

#include <openssl/evp.h>
#include <openssl/rand.h>

#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define VL_ENCRYPTION_MAX_SERVERS 8
#define VL_ENCRYPTION_MAX_RANGES 8
#define VL_ENCRYPTION_MAX_PADDING 65554
#define VL_ENCRYPTION_MAX_RANGE_VALUE 1000000

typedef struct {
    int probability;
    int minimum;
    int maximum;
} vl_range;

typedef struct {
    int useOpenSSL;
    uint8_t key[32];
    uint8_t iv[12];
    EVP_CIPHER_CTX *ctx;
} vl_crypto_context;

struct VLEncryptionClient {
    int mode;
    int enable0RTT;
    int keyCount;
    uint8_t keys[VL_ENCRYPTION_MAX_SERVERS][VL_MLKEM_PUBLIC_BYTES];
    int keyLengths[VL_ENCRYPTION_MAX_SERVERS];
    vl_range padding[VL_ENCRYPTION_MAX_RANGES];
    int paddingCount;
    vl_range delay[VL_ENCRYPTION_MAX_RANGES];
    int delayCount;
    char *cacheKey;
    int hardwareAES;
    int refCount;
    uint8_t keyHashes[VL_ENCRYPTION_MAX_SERVERS][32];
    int handshakeSize;
    pthread_mutex_t mutex;
    int cacheExpiry;
    uint8_t cacheSecret[64];
    uint8_t cacheTicket[16];
};

struct VLEncryption {
    VLEncryptionClient *client;
    void *handle;
    int (*readCallback)(void *context, void *buffer, unsigned int capacity);
    int (*writeCallback)(void *context, const void *buffer, unsigned int length);
    void *reserved0;
    void *reserved1;
    void (*closeCallback)(void *context);
    uint8_t keyMaterial[96];
    vl_crypto_context sendContext;
    vl_crypto_context recvContext;
    int recvKeyReady;
    int resumeAttempted;
    int firstRecordSeen;
    int stale;
    int failed;
    int passThrough;
    int readState;
    int readLength;
    uint8_t *pendingOutput;
    int pendingOutputLength;
    int randomMode;
    EVP_CIPHER_CTX *writeMask;
    EVP_CIPHER_CTX *readMask;
    int readMaskReady;
    int writeSkipRemaining;
    int readSkipRemaining;
    uint8_t writeHeader[5];
    int writeHeaderLength;
    uint8_t readHeader[5];
    int readHeaderLength;
    uint8_t readIV[16];
    int readIVLength;
    uint8_t *readBuffer;
    int readOffset;
    int readEnd;
    int readCapacity;
    uint8_t *plainBuffer;
    int plainOffset;
    int plainLength;
    int plainCapacity;
};

static const uint8_t kVLMagicIV[12] = {
    0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
    0xff, 0xff, 0xff, 0xff, 0xff, 0xff
};

static const uint8_t kVLZeroKey[32];

static const vl_range kVLDefaultPadding[2] = {
    { 100, 111, 1111 },
    { 50, 0, 3333 }
};

static const vl_range kVLDefaultDelay[1] = {
    { 75, 0, 111 }
};

static VLEncryptionClient *gVLClients[64];
static pthread_mutex_t gVLLock = PTHREAD_MUTEX_INITIALIZER;

static void vl_increment_iv(uint8_t iv[12])
{
    for (int i = 11; i >= 0; i--) {
        iv[i]++;
        if (iv[i] != 0) break;
    }
}

static uint32_t vl_uniform(uint32_t range)
{
    uint32_t threshold = (uint32_t)(-range) % range;
    uint32_t value;
    do {
        value = arc4random();
    } while (value < threshold);
    return value % range;
}

static int vl_choose_range(const vl_range *range)
{
    unsigned int random;
    do {
        random = arc4random();
    } while (random < 0x60);
    if (range->probability < (int)(random % 100)) return 0;
    int minimum = range->minimum;
    int maximum = range->maximum;
    if (minimum > maximum) {
        int swap = minimum;
        minimum = maximum;
        maximum = swap;
    }
    unsigned int span = (unsigned int)(maximum - minimum);
    if (span >= 2) minimum += (int)vl_uniform(span);
    return minimum;
}

static int vl_context_seal(vl_crypto_context *context,
                           const uint8_t *aad, size_t aadLength,
                           const uint8_t *plain, size_t plainLength,
                           uint8_t *output)
{
    vl_increment_iv(context->iv);
    if (!context->useOpenSSL) {
        crypto_aead_ctx state;
        crypto_aead_init_ietf(&state, context->key, context->iv);
        crypto_aead_write(&state, output, &output[plainLength], aad,
                          (size_t)aadLength, plain, plainLength);
        crypto_wipe(&state, sizeof(state));
        return 1;
    }
    int outl = 0;
    if (EVP_EncryptInit_ex(context->ctx, EVP_aes_256_gcm(), NULL, NULL, NULL) != 1) return 0;
    if (EVP_CIPHER_CTX_ctrl(context->ctx, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) != 1) return 0;
    if (EVP_EncryptInit_ex(context->ctx, NULL, NULL, context->key, context->iv) != 1) return 0;
    if (aadLength != 0 &&
        EVP_EncryptUpdate(context->ctx, NULL, &outl, aad, (int)aadLength) != 1) return 0;
    if (plainLength != 0 &&
        EVP_EncryptUpdate(context->ctx, output, &outl, plain, (int)plainLength) != 1) return 0;
    if (EVP_EncryptFinal_ex(context->ctx, &output[plainLength], &outl) != 1) return 0;
    if (EVP_CIPHER_CTX_ctrl(context->ctx, EVP_CTRL_GCM_GET_TAG, 16,
                            &output[plainLength]) != 1) return 0;
    return 1;
}

static int vl_context_open(vl_crypto_context *context,
                           const uint8_t *explicitIV,
                           const uint8_t *aad, size_t aadLength,
                           uint8_t *data, size_t dataLength)
{
    if (dataLength < 16) return 0;
    const uint8_t *iv;
    if (!explicitIV) {
        vl_increment_iv(context->iv);
        iv = context->iv;
    } else {
        iv = explicitIV;
    }
    size_t plainLength = dataLength - 16;
    if (!context->useOpenSSL) {
        crypto_aead_ctx state;
        crypto_aead_init_ietf(&state, context->key, iv);
        int result = crypto_aead_read(&state, data, &data[plainLength], aad,
                                      (size_t)aadLength, data, plainLength);
        crypto_wipe(&state, sizeof(state));
        return result == 0;
    }
    int outl = 0;
    if (EVP_DecryptInit_ex(context->ctx, EVP_aes_256_gcm(), NULL, NULL, NULL) != 1) return 0;
    if (EVP_CIPHER_CTX_ctrl(context->ctx, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) != 1) return 0;
    if (EVP_DecryptInit_ex(context->ctx, NULL, NULL, context->key, iv) != 1) return 0;
    if (aadLength != 0 &&
        EVP_DecryptUpdate(context->ctx, NULL, &outl, aad, (int)aadLength) != 1) return 0;
    if (plainLength != 0 &&
        EVP_DecryptUpdate(context->ctx, data, &outl, data, (int)plainLength) != 1) return 0;
    if (EVP_CIPHER_CTX_ctrl(context->ctx, EVP_CTRL_GCM_SET_TAG, 16,
                            &data[plainLength]) != 1) return 0;
    return EVP_DecryptFinal_ex(context->ctx, &data[plainLength], &outl) == 1;
}

static void vl_context_reset(vl_crypto_context *context)
{
    if (context->ctx) EVP_CIPHER_CTX_free(context->ctx);
    memset(context, 0, sizeof(*context));
}

static int vl_derive_ctr_context(EVP_CIPHER_CTX **contextPointer,
                                 const uint8_t *keyMaterial, int keyLength,
                                 const uint8_t iv[16])
{
    uint8_t key[32];
    VLBLAKE3DeriveKey("VLESS", 5, keyMaterial, (size_t)keyLength, key);
    if (*contextPointer) EVP_CIPHER_CTX_free(*contextPointer);
    *contextPointer = EVP_CIPHER_CTX_new();
    int result = 0;
    if (*contextPointer) {
        result = EVP_EncryptInit_ex(*contextPointer, EVP_aes_256_ctr(), NULL, key, iv) == 1;
        if (!result) result = 0;
    }
    crypto_wipe(key, sizeof(key));
    return result;
}

static int vl_ensure_buffer(uint8_t **buffer, int *start, int *end,
                            int *capacity, unsigned int need)
{
    int s = *start;
    int e = *end;
    int readStart = s;
    int readEnd = e;
    if (s != 0 && s == e) {
        readStart = 0;
        *end = 0;
        *start = 0;
        readEnd = *end;
    }
    int capacityValue = *capacity;
    unsigned int available = (unsigned int)(capacityValue - readEnd);
    if (available >= need) return 1;
    int length = e - s;
    if (readStart != 0 && (unsigned int)(capacityValue - length) >= need) {
        memmove(*buffer, *buffer + readStart, (size_t)length);
        *start = 0;
        *end = length;
        return 1;
    }
    if (capacityValue == 0) capacityValue = 0x8000;
    int newCapacity;
    unsigned int space;
    do {
        newCapacity = capacityValue;
        space = (unsigned int)(capacityValue - length);
        capacityValue *= 2;
    } while (space < need);
    uint8_t *newBuffer = malloc((size_t)newCapacity);
    if (!newBuffer) return 0;
    if (s != e) memcpy(newBuffer, *buffer + readStart, (size_t)length);
    free(*buffer);
    *buffer = newBuffer;
    *capacity = newCapacity;
    *start = 0;
    *end = length;
    return 1;
}

static int vl_parse_number(const char *text, size_t length, size_t *position,
                           int *value)
{
    if (*position >= length) return 0;
    int parsed = 0;
    int digits = 0;
    while (*position < length) {
        char c = text[*position];
        if (c < '0' || c > '9') break;
        if (digits >= 7) return 0;
        parsed = parsed * 10 + (c - '0');
        if (parsed > VL_ENCRYPTION_MAX_RANGE_VALUE) return 0;
        digits++;
        (*position)++;
    }
    if (digits == 0) return 0;
    *value = parsed;
    return 1;
}

static int vl_parse_padding(const char *text, size_t length, int values[3])
{
    size_t position = 0;
    for (int i = 0; i < 3; i++) {
        if (!vl_parse_number(text, length, &position, &values[i])) return 0;
        if (i < 2) {
            if (position >= length || text[position] != '-') return 0;
            position++;
        }
    }
    return position == length;
}

static int vl_parse_encryption_config(const char *text, VLEncryptionClient *client)
{
    memset(client, 0, sizeof(*client));
    if (!text) return 0;
    if (strncmp(text, "mlkem768x25519plus.", 19) != 0) return 0;
    const char *token = text + 19;
    int tokenIndex = 0;
    int lastTokenIndex = 0;
    int paddingGroups = 0;
    long long totalPadding = 0;
    int sawKey = 0;
    while (1) {
        const char *dot = strchr(token, '.');
        size_t length = dot ? (size_t)(dot - token) : strlen(token);
        if (tokenIndex == 1) {
            if (length != 4) return 0;
            if (memcmp(token, "0rtt", 4) == 0) {
                client->enable0RTT = 1;
            } else if (memcmp(token, "1rtt", 4) != 0) {
                return 0;
            }
            lastTokenIndex = 1;
        } else if (tokenIndex == 0) {
            if (length != 6) return 0;
            if (memcmp(token, "native", 6) == 0) {
                client->mode = 0;
            } else if (memcmp(token, "xorpub", 6) == 0) {
                client->mode = 1;
            } else if (memcmp(token, "random", 6) == 0) {
                client->mode = 2;
            } else {
                return 0;
            }
            lastTokenIndex = 0;
        } else {
            lastTokenIndex = tokenIndex;
            if (length <= 19) {
                if (sawKey) return 0;
                int values[3];
                if (!vl_parse_padding(token, length, values)) return 0;
                int usePaddingArray;
                if (paddingGroups == 0) {
                    if (values[0] < 100 || values[1] < 35 || values[2] < 35) return 0;
                    usePaddingArray = 1;
                } else {
                    usePaddingArray = (paddingGroups & 1) == 0;
                }
                if (usePaddingArray) {
                    if (client->paddingCount >= VL_ENCRYPTION_MAX_RANGES) return 0;
                    client->padding[client->paddingCount].probability = values[0];
                    client->padding[client->paddingCount].minimum = values[1];
                    client->padding[client->paddingCount].maximum = values[2];
                    client->paddingCount++;
                    int maximum = values[1] > values[2] ? values[1] : values[2];
                    totalPadding += maximum;
                } else {
                    if (client->delayCount >= VL_ENCRYPTION_MAX_RANGES) return 0;
                    client->delay[client->delayCount].probability = values[0];
                    client->delay[client->delayCount].minimum = values[1];
                    client->delay[client->delayCount].maximum = values[2];
                    client->delayCount++;
                }
                paddingGroups++;
                sawKey = 0;
            } else {
                if (client->keyCount >= VL_ENCRYPTION_MAX_SERVERS) return 0;
                size_t written = 0;
                if (!VLDecodeBase64Bytes(token, length,
                                         client->keys[client->keyCount],
                                         VL_MLKEM_PUBLIC_BYTES, &written)) {
                    return 0;
                }
                int keyLength;
                if (written == 32) {
                    keyLength = 32;
                } else if (written == VL_MLKEM_PUBLIC_BYTES) {
                    if (!VLMLKEMCheckPublicKey(client->keys[client->keyCount])) return 0;
                    keyLength = VL_MLKEM_PUBLIC_BYTES;
                } else {
                    return 0;
                }
                sawKey = 1;
                client->keyLengths[client->keyCount] = keyLength;
                client->keyCount++;
            }
        }
        if (!dot) break;
        token = dot + 1;
        tokenIndex = lastTokenIndex + 1;
    }
    if (lastTokenIndex < 2) return 0;
    if (totalPadding >= VL_ENCRYPTION_MAX_PADDING) return 0;
    return client->keyCount != 0;
}

static void vl_free_client(VLEncryptionClient *client)
{
    if (!client) return;
    pthread_mutex_destroy(&client->mutex);
    free(client->cacheKey);
    crypto_wipe(client, sizeof(*client));
    free(client);
}

int VLEncryptionIsPlain(const char *encryption)
{
    if (!encryption || encryption[0] == '\0') return 1;
    return strcmp(encryption, "none") == 0;
}

int VLEncryptionValidate(const char *encryption)
{
    VLEncryptionClient *client = calloc(1, sizeof(*client));
    if (!client) return 0;
    int result = vl_parse_encryption_config(encryption, client);
    crypto_wipe(client, sizeof(*client));
    free(client);
    return result;
}

int VLEncryptionHardwareAES(void)
{
    return 0;
}

VLEncryptionClient *VLEncryptionClientShared(const char *identity,
                                             const char *encryption,
                                             int hardwareAES)
{
    if (!identity || !encryption) return 0;
    size_t keyLength = strlen(identity) + strlen(encryption) + 4;
    char *cacheKey = malloc(keyLength);
    if (!cacheKey) return 0;
    snprintf(cacheKey, keyLength, "%d|%s|%s", hardwareAES ? 1 : 0, identity,
             encryption);

    pthread_mutex_lock(&gVLLock);
    int freeSlot = -1;
    for (int i = 0; i < 64; i++) {
        VLEncryptionClient *candidate = gVLClients[i];
        if (!candidate) {
            if (freeSlot < 0) freeSlot = i;
            continue;
        }
        if (strcmp(candidate->cacheKey, cacheKey) == 0) {
            candidate->refCount++;
            pthread_mutex_unlock(&gVLLock);
            free(cacheKey);
            return candidate;
        }
    }

    VLEncryptionClient *client = calloc(1, sizeof(*client));
    if (!client) {
        pthread_mutex_unlock(&gVLLock);
        free(cacheKey);
        return 0;
    }
    if (!vl_parse_encryption_config(encryption, client)) {
        free(client);
        pthread_mutex_unlock(&gVLLock);
        free(cacheKey);
        return 0;
    }
    client->cacheKey = strdup(cacheKey);
    if (!client->cacheKey || pthread_mutex_init(&client->mutex, NULL) != 0) {
        free(client->cacheKey);
        free(client);
        pthread_mutex_unlock(&gVLLock);
        free(cacheKey);
        return 0;
    }
    client->hardwareAES = hardwareAES;
    client->refCount = 1;
    if (client->keyCount != 0) {
        int total = 0;
        for (int i = 0; i < client->keyCount; i++) {
            VLBLAKE3Hash(client->keys[i], (size_t)client->keyLengths[i],
                         client->keyHashes[i]);
            total += client->keyLengths[i] == 32 ? 64 : 1120;
        }
        client->handshakeSize = total - 32;
    } else {
        client->handshakeSize -= 32;
    }

    int slot = freeSlot;
    if (slot < 0) {
        slot = (int)(arc4random() & 0x3F);
        VLEncryptionClient *old = gVLClients[slot];
        if (old) {
            old->refCount--;
            if (old->refCount == 0) vl_free_client(old);
        }
    }
    gVLClients[slot] = client;
    client->refCount++;
    pthread_mutex_unlock(&gVLLock);
    free(cacheKey);
    return client;
}

void VLEncryptionClientRelease(VLEncryptionClient *client)
{
    if (!client) return;
    pthread_mutex_lock(&gVLLock);
    int remaining = --client->refCount;
    pthread_mutex_unlock(&gVLLock);
    if (remaining == 0) vl_free_client(client);
}

VLEncryption *VLEncryptionOpen(VLEncryptionClient *client, const VLEncryptionIO *io,
                               int *status)
{
    int resultStatus = 2;
    VLEncryption *encryption = calloc(1, sizeof(*encryption));
    if (!encryption) {
        if (status) *status = 2;
        return 0;
    }
    encryption->client = client;
    if (io) {
        encryption->handle = io->context;
        encryption->readCallback = io->read;
        encryption->writeCallback = io->write;
        encryption->reserved0 = io->reserved0;
        encryption->reserved1 = io->reserved1;
        encryption->closeCallback = io->close;
    }
    encryption->readState = 2;

    uint8_t *handshake = 0;
    uint8_t *mlkemPrivate = 0;
    uint8_t *clientKeyBlock = 0;
    vl_crypto_context outer;
    memset(&outer, 0, sizeof(outer));
    uint8_t sharedSecret[32];
    uint8_t ephemeralPrivate[32];
    uint8_t x25519Private[32];
    uint8_t combinedShared[64];
    uint8_t response[1136];
    uint8_t ticketResponse[32];
    uint8_t cachedTicket[16];
    uint8_t twoBytes[2];
    uint8_t messageType[2];
    uint16_t resumeLength = 0x2000;
    int chunks[VL_ENCRYPTION_MAX_RANGES];
    int delays[VL_ENCRYPTION_MAX_RANGES];
    int chunkCount;
    int delayCount;
    int handshakeSize = client->handshakeSize;
    int totalPadding = 0;
    memset(sharedSecret, 0, sizeof(sharedSecret));
    memset(ephemeralPrivate, 0, sizeof(ephemeralPrivate));
    memset(x25519Private, 0, sizeof(x25519Private));
    memset(combinedShared, 0, sizeof(combinedShared));
    memset(response, 0, sizeof(response));
    memset(ticketResponse, 0, sizeof(ticketResponse));
    memset(cachedTicket, 0, sizeof(cachedTicket));
    memset(twoBytes, 0, sizeof(twoBytes));
    memset(messageType, 0, sizeof(messageType));
    memset(chunks, 0, sizeof(chunks));
    memset(delays, 0, sizeof(delays));

    if (client->paddingCount != 0) {
        chunkCount = client->paddingCount;
        delayCount = client->delayCount;
        for (int i = 0; i < chunkCount; i++) {
            chunks[i] = vl_choose_range(&client->padding[i]);
            totalPadding += chunks[i];
        }
        for (int i = 0; i < delayCount; i++) {
            delays[i] = vl_choose_range(&client->delay[i]);
        }
    } else {
        chunkCount = 2;
        delayCount = 1;
        for (int i = 0; i < chunkCount; i++) {
            chunks[i] = vl_choose_range(&kVLDefaultPadding[i]);
            totalPadding += chunks[i];
        }
        delays[0] = vl_choose_range(&kVLDefaultDelay[0]);
    }
    if (totalPadding < 0x23) goto cleanup;

    handshake = calloc(1, (size_t)handshakeSize + 1266 + (size_t)totalPadding);
    mlkemPrivate = malloc(VL_MLKEM_PRIVATE_BYTES);
    clientKeyBlock = malloc(1216);
    if (!handshake || !mlkemPrivate || !clientKeyBlock) goto cleanup;
    if (RAND_bytes(handshake, 16) != 1) goto cleanup;

    int handshakeOK = 1;
    int completed = 0;
    if (client->keyCount != 0) {
        EVP_CIPHER_CTX *chainContext = 0;
        uint8_t *outPointer = handshake + 16;
        for (int index = 0; index < client->keyCount; index++) {
            int keyLength = client->keyLengths[index];
            const uint8_t *serverKey = client->keys[index];
            int inLength = keyLength == 32 ? 32 : 1088;
            uint8_t *keyShare = outPointer;
            int ok;
            if (keyLength == 32) {
                ok = 0;
                if (RAND_bytes(ephemeralPrivate, 32) == 1) {
                    crypto_x25519_public_key(keyShare, ephemeralPrivate);
                    crypto_x25519(sharedSecret, ephemeralPrivate, serverKey);
                    ok = crypto_verify32(sharedSecret, kVLZeroKey) != 0;
                }
                crypto_wipe(ephemeralPrivate, sizeof(ephemeralPrivate));
            } else {
                ok = VLMLKEMEncapsulate(keyShare, sharedSecret, serverKey);
            }
            if (!ok) {
                handshakeOK = 0;
                break;
            }
            if (client->mode != 0) {
                EVP_CIPHER_CTX *temporary = 0;
                if (vl_derive_ctr_context(&temporary, serverKey, keyLength,
                                          handshake) == 0) {
                    ok = 0;
                } else {
                    int outl = 0;
                    ok = EVP_EncryptUpdate(temporary, keyShare, &outl, keyShare,
                                           inLength) == 1;
                }
                if (temporary) EVP_CIPHER_CTX_free(temporary);
                if (!ok) {
                    handshakeOK = 0;
                    break;
                }
            }
            if (chainContext) {
                int outl = 0;
                if (EVP_EncryptUpdate(chainContext, keyShare, &outl, keyShare, 32) != 1) {
                    handshakeOK = 0;
                    break;
                }
            }
            if (index + 1 == client->keyCount) {
                completed = 1;
                break;
            }
            if (vl_derive_ctr_context(&chainContext, sharedSecret, 32, handshake) == 0) {
                handshakeOK = 0;
                break;
            }
            int outl = 0;
            if (EVP_EncryptUpdate(chainContext, &keyShare[inLength], &outl,
                                  client->keyHashes[index + 1], 32) != 1) {
                handshakeOK = 0;
                break;
            }
            outPointer = &keyShare[inLength + 32];
        }
        if (chainContext) EVP_CIPHER_CTX_free(chainContext);
    }
    if (!handshakeOK || !completed) goto cleanup;

    memset(&outer, 0, sizeof(outer));
    outer.useOpenSSL = client->hardwareAES;
    VLBLAKE3DeriveKey(handshake, 16, sharedSecret, sizeof(sharedSecret), outer.key);
    if (outer.useOpenSSL) {
        outer.ctx = EVP_CIPHER_CTX_new();
        if (!outer.ctx) goto cleanup;
    }

    int cached = 0;
    if (client->enable0RTT != 0) {
        pthread_mutex_lock(&client->mutex);
        if ((int)time(NULL) < client->cacheExpiry) {
            memcpy(encryption->keyMaterial, client->cacheSecret, 64);
            memcpy(cachedTicket, client->cacheTicket, 16);
            pthread_mutex_unlock(&client->mutex);
            memcpy(encryption->keyMaterial + 64, sharedSecret, sizeof(sharedSecret));
            encryption->pendingOutputLength = handshakeSize + 66;
            uint8_t *offset16 = handshake + handshakeSize + 16;
            uint8_t *offset34 = handshake + handshakeSize + 34;
            if (!vl_context_seal(&outer, 0, 0, (const uint8_t *)&resumeLength, 2,
                                 offset16)) goto cleanup;
            if (!vl_context_seal(&outer, 0, 0, cachedTicket, 16, offset34)) goto cleanup;
            int aes = client->hardwareAES;
            vl_context_reset(&encryption->sendContext);
            encryption->sendContext.useOpenSSL = aes;
            VLBLAKE3DeriveKey(offset34, 32, encryption->keyMaterial, 96,
                              encryption->sendContext.key);
            if (aes) {
                encryption->sendContext.ctx = EVP_CIPHER_CTX_new();
                if (!encryption->sendContext.ctx) goto cleanup;
            }
            encryption->pendingOutput = malloc((size_t)encryption->pendingOutputLength);
            if (!encryption->pendingOutput) goto cleanup;
            memcpy(encryption->pendingOutput, handshake,
                   (size_t)encryption->pendingOutputLength);
            if (client->mode == 2) {
                if (vl_derive_ctr_context(&encryption->writeMask,
                                          encryption->keyMaterial, 96, handshake) == 0) {
                    goto cleanup;
                }
                encryption->randomMode = 1;
                encryption->writeSkipRemaining = encryption->pendingOutputLength;
                encryption->readSkipRemaining = 16;
            }
            resultStatus = 0;
            encryption->resumeAttempted = 1;
            encryption->readState = 0;
            cached = 1;
        } else {
            pthread_mutex_unlock(&client->mutex);
        }
    }
    if (cached) goto cleanup;

    messageType[0] = 0x04;
    messageType[1] = 0xd0;
    uint8_t *keyBlockPointer = handshake + handshakeSize + 34;
    if (!VLMLKEMKeyPair(keyBlockPointer, mlkemPrivate)) goto cleanup;
    if (RAND_bytes(x25519Private, 32) != 1) goto cleanup;
    crypto_x25519_public_key(handshake + handshakeSize + 1218, x25519Private);
    memcpy(clientKeyBlock, keyBlockPointer, 1216);
    if (!vl_context_seal(&outer, 0, 0, messageType, 2,
                         handshake + handshakeSize + 16)) goto cleanup;
    if (!vl_context_seal(&outer, 0, 0, keyBlockPointer, 1216, keyBlockPointer)) goto cleanup;
    messageType[0] = (uint8_t)((totalPadding - 18) >> 8);
    messageType[1] = (uint8_t)(totalPadding - 18);
    if (!vl_context_seal(&outer, 0, 0, messageType, 2,
                         handshake + handshakeSize + 1266)) goto cleanup;
    uint8_t *paddingPointer = handshake + handshakeSize + 1284;
    if (!vl_context_seal(&outer, 0, 0, paddingPointer, (size_t)(totalPadding - 34),
                         paddingPointer)) goto cleanup;

    resultStatus = 1;
    int offset = 0;
    int delayIndex = 0;
    int sentLength = handshakeSize + 1266 + chunks[0];
    while (1) {
        if (sentLength != 0 &&
            encryption->writeCallback(encryption->handle, &handshake[offset],
                                      (unsigned int)sentLength) == 0) {
            goto cleanup;
        }
        if (delayIndex < delayCount) {
            int delay = delays[delayIndex];
            if (delay >= 1) usleep((useconds_t)delay * 1000);
        }
        if (delayIndex + 1 >= chunkCount) break;
        offset += sentLength;
        delayIndex++;
        sentLength = chunks[delayIndex];
    }

    int received = 0;
    while (received < 1136) {
        int amount;
        do {
            amount = encryption->readCallback(encryption->handle,
                                              response + received,
                                              (unsigned int)(1136 - received));
        } while (amount == -2);
        received += amount;
        resultStatus = 1;
        if (amount < 1) goto cleanup;
    }
    resultStatus = 3;
    if (!vl_context_open(&outer, kVLMagicIV, 0, 0, response, 1136)) goto cleanup;
    if (!VLMLKEMDecapsulate(combinedShared, response, mlkemPrivate)) goto cleanup;
    crypto_x25519(combinedShared + 32, x25519Private, response + 1088);
    if (crypto_verify32(combinedShared + 32, kVLZeroKey) == 0) goto cleanup;
    memcpy(encryption->keyMaterial, combinedShared, 64);
    memcpy(encryption->keyMaterial + 64, sharedSecret, 32);
    int aes = client->hardwareAES;
    vl_context_reset(&encryption->sendContext);
    encryption->sendContext.useOpenSSL = aes;
    VLBLAKE3DeriveKey(clientKeyBlock, 1216, encryption->keyMaterial, 96,
                      encryption->sendContext.key);
    if (aes) {
        resultStatus = 2;
        encryption->sendContext.ctx = EVP_CIPHER_CTX_new();
        if (!encryption->sendContext.ctx) goto cleanup;
    }
    vl_context_reset(&encryption->recvContext);
    encryption->recvContext.useOpenSSL = aes;
    VLBLAKE3DeriveKey(response, 1120, encryption->keyMaterial, 96,
                      encryption->recvContext.key);
    if (aes) {
        resultStatus = 2;
        encryption->recvContext.ctx = EVP_CIPHER_CTX_new();
        if (!encryption->recvContext.ctx) goto cleanup;
    }
    encryption->recvKeyReady = 1;
    received = 0;
    while (received < 32) {
        int amount;
        do {
            amount = encryption->readCallback(encryption->handle,
                                              ticketResponse + received,
                                              (unsigned int)(32 - received));
        } while (amount == -2);
        received += amount;
        resultStatus = 1;
        if (amount < 1) goto cleanup;
    }
    resultStatus = 3;
    if (!vl_context_open(&encryption->recvContext, 0, 0, 0, ticketResponse, 32)) {
        goto cleanup;
    }
    int ticketLifetime = (ticketResponse[0] << 8) | ticketResponse[1];
    if (client->enable0RTT != 0 && ticketLifetime != 0) {
        pthread_mutex_lock(&client->mutex);
        client->cacheExpiry = (int)(time(NULL) + ticketLifetime);
        memcpy(client->cacheSecret, combinedShared, 64);
        memcpy(client->cacheTicket, ticketResponse, 16);
        pthread_mutex_unlock(&client->mutex);
    }
    received = 0;
    while (received < 18) {
        int amount;
        do {
            amount = encryption->readCallback(encryption->handle,
                                              twoBytes + received,
                                              (unsigned int)(18 - received));
        } while (amount == -2);
        received += amount;
        resultStatus = 1;
        if (amount < 1) goto cleanup;
    }
    resultStatus = 3;
    if (!vl_context_open(&encryption->recvContext, 0, 0, 0, twoBytes, 18)) {
        goto cleanup;
    }
    int nextLength = (twoBytes[0] << 8) | twoBytes[1];
    encryption->readLength = nextLength;
    if (nextLength >= 16) {
        resultStatus = 0;
        encryption->readState = 1;
        if (client->mode == 2) {
            resultStatus = 2;
            if (vl_derive_ctr_context(&encryption->writeMask,
                                      encryption->keyMaterial, 96, handshake) != 0 &&
                vl_derive_ctr_context(&encryption->readMask,
                                      encryption->keyMaterial, 96, ticketResponse) != 0) {
                resultStatus = 0;
                encryption->randomMode = 1;
                encryption->readMaskReady = 1;
                encryption->readSkipRemaining = nextLength;
            }
        }
    }

cleanup:
    if (outer.ctx) EVP_CIPHER_CTX_free(outer.ctx);
    crypto_wipe(&outer, sizeof(outer));
    crypto_wipe(sharedSecret, sizeof(sharedSecret));
    crypto_wipe(ephemeralPrivate, sizeof(ephemeralPrivate));
    crypto_wipe(x25519Private, sizeof(x25519Private));
    crypto_wipe(combinedShared, sizeof(combinedShared));
    crypto_wipe(response, sizeof(response));
    crypto_wipe(ticketResponse, sizeof(ticketResponse));
    crypto_wipe(cachedTicket, sizeof(cachedTicket));
    crypto_wipe(twoBytes, sizeof(twoBytes));
    crypto_wipe(messageType, sizeof(messageType));
    if (mlkemPrivate) {
        crypto_wipe(mlkemPrivate, VL_MLKEM_PRIVATE_BYTES);
        free(mlkemPrivate);
    }
    if (clientKeyBlock) crypto_wipe(clientKeyBlock, 1216);
    free(clientKeyBlock);
    free(handshake);
    if (status) *status = resultStatus;
    if (resultStatus != 0) {
        if (encryption) {
            encryption->closeCallback = 0;
            VLEncryptionClose(encryption);
        }
        return 0;
    }
    return encryption;
}

void VLEncryptionClose(VLEncryption *encryption)
{
    if (!encryption) return;
    if (encryption->sendContext.ctx) EVP_CIPHER_CTX_free(encryption->sendContext.ctx);
    crypto_wipe(&encryption->sendContext, sizeof(encryption->sendContext));
    if (encryption->recvContext.ctx) EVP_CIPHER_CTX_free(encryption->recvContext.ctx);
    crypto_wipe(&encryption->recvContext, sizeof(encryption->recvContext));
    if (encryption->writeMask) EVP_CIPHER_CTX_free(encryption->writeMask);
    encryption->writeMask = 0;
    if (encryption->readMask) EVP_CIPHER_CTX_free(encryption->readMask);
    encryption->readMask = 0;
    if (encryption->closeCallback) encryption->closeCallback(encryption->handle);
    free(encryption->pendingOutput);
    free(encryption->readBuffer);
    uint8_t *plainBuffer = encryption->plainBuffer;
    if (plainBuffer) crypto_wipe(plainBuffer, (size_t)encryption->plainCapacity);
    free(plainBuffer);
    crypto_wipe(encryption, sizeof(*encryption));
    free(encryption);
}

static int vl_process_random_read(VLEncryption *encryption, uint8_t *data,
                                  size_t length)
{
    if (length == 0) return 1;
    while (!encryption->readMaskReady) {
        int have = encryption->readIVLength;
        int take = 16 - have;
        if (take > (int)length) take = (int)length;
        memcpy(encryption->readIV + have, data, (size_t)take);
        encryption->readIVLength = have + take;
        encryption->readSkipRemaining -= take;
        if (encryption->readIVLength < 16) return 1;
        if (!vl_derive_ctr_context(&encryption->readMask, encryption->keyMaterial, 96,
                                   encryption->readIV)) {
            return 0;
        }
        encryption->readMaskReady = 1;
        length -= (size_t)take;
        if (length == 0) return 1;
        data += take;
    }
    for (;;) {
        int skip = encryption->readSkipRemaining;
        if ((int)length <= skip) {
            encryption->readSkipRemaining = skip - (int)length;
            return 1;
        }
        encryption->readSkipRemaining = 0;
        int remaining = (int)length - skip;
        int headerLength = encryption->readHeaderLength;
        uint8_t *pointer = data + skip;
        int need = 5 - headerLength;
        if (remaining >= need) {
            int outl = 0;
            if (headerLength != 5 &&
                EVP_EncryptUpdate(encryption->readMask, pointer, &outl, pointer,
                                  need) != 1) {
                return 0;
            }
            memcpy(encryption->readHeader + headerLength, pointer, (size_t)need);
            int payload = 0;
            if (encryption->readHeader[0] == 23 &&
                encryption->readHeader[1] == 3 &&
                encryption->readHeader[2] == 3) {
                payload = (encryption->readHeader[3] << 8) |
                          encryption->readHeader[4];
            }
            encryption->readSkipRemaining = payload;
            encryption->readHeaderLength = 0;
            length = (size_t)(remaining - need);
            if (length == 0) return 1;
            data += skip + need;
        } else {
            int outl = 0;
            if (remaining != 0 &&
                EVP_EncryptUpdate(encryption->readMask, pointer, &outl, pointer,
                                  remaining) != 1) {
                return 0;
            }
            memcpy(encryption->readHeader + headerLength, pointer,
                   (size_t)remaining);
            encryption->readHeaderLength += remaining;
            return 1;
        }
    }
}

static int vl_mask_write_headers(VLEncryption *encryption, uint8_t *data,
                                 int total)
{
    int skip = encryption->writeSkipRemaining;
    if (total <= skip) {
        encryption->writeSkipRemaining = skip - total;
        return 1;
    }
    uint8_t *base = data;
    int remainingTotal = total;
    int positionSkip = skip;
    for (;;) {
        int available = remainingTotal - positionSkip;
        encryption->writeSkipRemaining = 0;
        uint8_t *pointer = base + positionSkip;
        int headerLength = encryption->writeHeaderLength;
        int savedSkip = positionSkip;
        int need = 5 - headerLength;
        uint8_t *headerDestination = encryption->writeHeader + headerLength;
        if (available < need) {
            memcpy(headerDestination, base + positionSkip, (size_t)available);
            encryption->writeHeaderLength += available;
            int outl = 0;
            if (available != 0 &&
                EVP_EncryptUpdate(encryption->writeMask, pointer, &outl, pointer,
                                  available) != 1) {
                return 0;
            }
            return 1;
        }
        uint8_t *savedBase = base;
        memcpy(headerDestination, base + positionSkip, (size_t)need);
        int payload = 0;
        if (encryption->writeHeader[0] == 23 &&
            encryption->writeHeader[1] == 3 &&
            encryption->writeHeader[2] == 3) {
            payload = (encryption->writeHeader[3] << 8) |
                      encryption->writeHeader[4];
        }
        encryption->writeSkipRemaining = payload;
        encryption->writeHeaderLength = 0;
        int outl = 0;
        if (headerLength != 5 &&
            EVP_EncryptUpdate(encryption->writeMask, pointer, &outl, pointer,
                              need) != 1) {
            return 0;
        }
        if (available == need) return 1;
        remainingTotal = available - need;
        if (remainingTotal <= encryption->writeSkipRemaining) {
            encryption->writeSkipRemaining -= remainingTotal;
            return 1;
        }
        base = savedBase + savedSkip + need;
        positionSkip = encryption->writeSkipRemaining;
    }
}

int VLEncryptionWrite(VLEncryption *encryption, const void *bytes,
                      unsigned int length)
{
    if (encryption->failed) return 0;
    if (length == 0) return 1;
    int pendingLength = encryption->pendingOutputLength;
    size_t allocationSize = (size_t)length +
                            21 * ((size_t)(length + 0x1fff) >> 13) +
                            (size_t)pendingLength;
    uint8_t *output = malloc(allocationSize);
    if (!output) return 0;
    int outputLength = 0;
    if (pendingLength != 0) {
        memcpy(output, encryption->pendingOutput, (size_t)pendingLength);
        outputLength = pendingLength;
    }
    unsigned int inputOffset = 0;
    while (inputOffset < length) {
        int chunk = length - inputOffset > 0x2000 ? 0x2000 : (int)(length - inputOffset);
        uint8_t *record = output + outputLength;
        record[0] = 23;
        record[1] = 3;
        record[2] = 3;
        record[3] = (uint8_t)((chunk + 16) >> 8);
        record[4] = (uint8_t)(chunk + 16);
        int rekey = memcmp(encryption->sendContext.iv, kVLMagicIV, 12) == 0;
        if (!vl_context_seal(&encryption->sendContext, record, 5,
                             (const uint8_t *)bytes + inputOffset, (size_t)chunk,
                             record + 5)) {
            goto failure;
        }
        if (rekey) {
            int aes = encryption->client->hardwareAES;
            vl_context_reset(&encryption->sendContext);
            encryption->sendContext.useOpenSSL = aes;
            VLBLAKE3DeriveKey(record, (size_t)chunk + 21,
                              encryption->keyMaterial, 96,
                              encryption->sendContext.key);
            if (aes) {
                encryption->sendContext.ctx = EVP_CIPHER_CTX_new();
                if (!encryption->sendContext.ctx) goto failure;
            }
        }
        inputOffset += (unsigned int)chunk;
        outputLength += chunk + 21;
    }
    int totalLength = outputLength;
    if (encryption->randomMode != 0 && totalLength != 0) {
        if (!vl_mask_write_headers(encryption, output, totalLength)) goto failure;
    }
    int success = encryption->writeCallback(encryption->handle, output,
                                            (unsigned int)totalLength) != 0;
    free(output);
    if (encryption->pendingOutputLength != 0) {
        free(encryption->pendingOutput);
        encryption->pendingOutput = 0;
        encryption->pendingOutputLength = 0;
    }
    if (!success) encryption->failed = 1;
    return success;

failure:
    free(output);
    if (encryption->pendingOutputLength != 0) {
        free(encryption->pendingOutput);
        encryption->pendingOutput = 0;
        encryption->pendingOutputLength = 0;
    }
    encryption->failed = 1;
    return 0;
}

int VLEncryptionRead(VLEncryption *encryption, void *bytes, unsigned int capacity)
{
    if (capacity == 0) return -2;
    if (encryption->plainLength > encryption->plainOffset) goto copyPlain;
    int readOnce = 0;
    for (;;) {
        if (encryption->failed) return -1;
        if (encryption->passThrough) {
            int available = encryption->readEnd - encryption->readOffset;
            if (available <= 0) {
                int amount = encryption->readCallback(encryption->handle, bytes,
                                                      capacity);
                if (amount >= 1 && encryption->randomMode != 0 &&
                    !vl_process_random_read(encryption, (uint8_t *)bytes,
                                            (size_t)amount)) {
                    goto fail;
                }
                return amount;
            }
            int amount = available < (int)capacity ? available : (int)capacity;
            memcpy(bytes, encryption->readBuffer + encryption->readOffset,
                   (size_t)amount);
            encryption->readOffset += amount;
            return amount;
        }
        for (;;) {
            int state = encryption->readState;
            int position = encryption->readOffset;
            int continueState = 1;
            while (continueState) {
                int available = encryption->readEnd - position;
                uint8_t *raw = encryption->readBuffer + position;
                if (state == 1) {
                    int need = encryption->readLength;
                    if (available < need) goto readMore;
                    if (!vl_context_open(&encryption->recvContext, 0, 0, 0, raw,
                                         (size_t)need)) {
                        goto fail;
                    }
                    position = encryption->readOffset + need;
                    state = 2;
                } else if (state != 0) {
                    if (available >= 5) {
                        int payload = 0;
                        if (raw[0] == 23 && raw[1] == 3 && raw[2] == 3) {
                            payload = (raw[3] << 8) | raw[4];
                        }
                        if (raw[0] != 23 || raw[1] != 3 || raw[2] != 3 ||
                            (unsigned int)(payload - 17) >= 0x40f0) {
                            if (encryption->resumeAttempted &&
                                !encryption->firstRecordSeen) {
                                encryption->stale = 1;
                                VLEncryptionClient *client = encryption->client;
                                pthread_mutex_lock(&client->mutex);
                                if (crypto_verify64(encryption->keyMaterial,
                                                    client->cacheSecret) == 0) {
                                    client->cacheExpiry = 0;
                                }
                                pthread_mutex_unlock(&client->mutex);
                            }
                            goto fail;
                        }
                        int recordLength = payload + 5;
                        if (available < recordLength) goto readMore;
                        encryption->firstRecordSeen = 1;
                        int opened;
                        if (memcmp(encryption->recvContext.iv, kVLMagicIV, 12) == 0) {
                            vl_crypto_context replacement;
                            memset(&replacement, 0, sizeof(replacement));
                            int aes = encryption->client->hardwareAES;
                            replacement.useOpenSSL = aes;
                            VLBLAKE3DeriveKey(raw, (size_t)recordLength,
                                              encryption->keyMaterial, 96,
                                              replacement.key);
                            if (aes) {
                                replacement.ctx = EVP_CIPHER_CTX_new();
                                if (!replacement.ctx) goto fail;
                            }
                            opened = vl_context_open(&encryption->recvContext, 0, raw, 5,
                                                     raw + 5, (size_t)payload);
                            if (!opened) {
                                if (replacement.ctx) EVP_CIPHER_CTX_free(replacement.ctx);
                                goto fail;
                            }
                            if (encryption->recvContext.ctx) {
                                EVP_CIPHER_CTX_free(encryption->recvContext.ctx);
                            }
                            crypto_wipe(&encryption->recvContext,
                                        sizeof(encryption->recvContext));
                            encryption->recvContext = replacement;
                        } else {
                            opened = vl_context_open(&encryption->recvContext, 0, raw, 5,
                                                     raw + 5, (size_t)payload);
                        }
                        if (!opened) goto fail;
                        if (!vl_ensure_buffer(&encryption->plainBuffer,
                                              &encryption->plainOffset,
                                              &encryption->plainLength,
                                              &encryption->plainCapacity,
                                              (unsigned int)(payload - 16))) {
                            goto fail;
                        }
                        memcpy(encryption->plainBuffer + encryption->plainLength,
                               raw + 5, (size_t)(payload - 16));
                        encryption->plainLength += payload - 16;
                        encryption->readOffset += recordLength;
                        if (encryption->plainLength <= encryption->plainOffset) {
                            position = encryption->readOffset;
                            state = 2;
                            continue;
                        }
                        goto copyPlain;
                    }
                    goto readMore;
                } else {
                    if (available < 16) goto readMore;
                    int aes = encryption->client->hardwareAES;
                    vl_context_reset(&encryption->recvContext);
                    encryption->recvContext.useOpenSSL = aes;
                    VLBLAKE3DeriveKey(raw, 16, encryption->keyMaterial, 96,
                                      encryption->recvContext.key);
                    if (aes) {
                        encryption->recvContext.ctx = EVP_CIPHER_CTX_new();
                        if (!encryption->recvContext.ctx) goto fail;
                    }
                    encryption->recvKeyReady = 1;
                    position = encryption->readOffset + 16;
                    state = 2;
                }
                encryption->readState = 2;
                encryption->readOffset = position;
                continueState = 0;
                break;
            }
            continue;
        }
    readMore:
        if (readOnce) return -2;
        if (!vl_ensure_buffer(&encryption->readBuffer, &encryption->readOffset,
                              &encryption->readEnd, &encryption->readCapacity,
                              0x4000)) {
            goto fail;
        }
        int amount = encryption->readCallback(encryption->handle,
                                              encryption->readBuffer +
                                                  encryption->readEnd,
                                              0x4000);
        if (amount < 1) return amount;
        if (encryption->randomMode != 0 &&
            !vl_process_random_read(encryption, encryption->readBuffer +
                                                   encryption->readEnd,
                                    (size_t)amount)) {
            goto fail;
        }
        readOnce = 1;
        encryption->readEnd += amount;
    }
copyPlain:
    {
        int available = encryption->plainLength - encryption->plainOffset;
        int amount = available < (int)capacity ? available : (int)capacity;
        memcpy(bytes, encryption->plainBuffer + encryption->plainOffset,
               (size_t)amount);
        encryption->plainOffset += amount;
        return amount;
    }
fail:
    encryption->failed = 1;
    return -1;
}

int VLEncryptionPending(VLEncryption *encryption)
{
    if (encryption->plainLength > encryption->plainOffset) return 1;
    int available = encryption->readEnd - encryption->readOffset;
    if (encryption->passThrough) return available != 0;
    int state = encryption->readState;
    if (state == 1) return available >= encryption->readLength;
    if (state != 0) {
        if (available >= 5) {
            uint8_t *header = encryption->readBuffer + encryption->readOffset;
            int payload = 0;
            if (header[0] == 23 && header[1] == 3 && header[2] == 3) {
                payload = (header[3] << 8) | header[4];
            }
            return (unsigned int)(payload - 17) > 0x40ef ||
                   available >= payload + 5;
        }
        return 0;
    }
    return available > 15;
}

int VLEncryptionStale(VLEncryption *encryption)
{
    return encryption->stale;
}

VLEncryption *VLEncryptionPassThrough(VLEncryption *encryption)
{
    encryption->passThrough = 1;
    return encryption;
}
