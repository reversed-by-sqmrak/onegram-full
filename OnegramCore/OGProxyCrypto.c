#include "OGProxyInternal.h"
#include "VLBLAKE3.h"
#include "VLESSEncoding.h"
#include "monocypher.h"

#include <openssl/aes.h>
#include <openssl/evp.h>
#include <openssl/hmac.h>
#include <openssl/md5.h>
#include <openssl/sha.h>

#include <stdlib.h>
#include <string.h>
#include <strings.h>

#define BLAKE3_CHUNK_START 1u
#define BLAKE3_CHUNK_END 2u
#define BLAKE3_PARENT 4u
#define BLAKE3_ROOT 8u
#define BLAKE3_DERIVE_KEY_CONTEXT 32u
#define BLAKE3_DERIVE_KEY_MATERIAL 64u

static const uint32_t kBLAKE3IV[8] = {
    0x6A09E667u, 0xBB67AE85u, 0x3C6EF372u, 0xA54FF53Au,
    0x510E527Fu, 0x9B05688Cu, 0x1F83D9ABu, 0x5BE0CD19u
};

static const uint8_t kBLAKE3Permutation[16] = {
    2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8
};

static uint32_t rotateRight32(uint32_t value, unsigned int bits)
{
    return (value >> bits) | (value << (32 - bits));
}

#define BLAKE3_G(s, a, b, c, d, x, y) \
    do { \
        s[a] = s[a] + s[b] + (x); \
        s[d] = rotateRight32(s[d] ^ s[a], 16); \
        s[c] = s[c] + s[d]; \
        s[b] = rotateRight32(s[b] ^ s[c], 12); \
        s[a] = s[a] + s[b] + (y); \
        s[d] = rotateRight32(s[d] ^ s[a], 8); \
        s[c] = s[c] + s[d]; \
        s[b] = rotateRight32(s[b] ^ s[c], 7); \
    } while (0)

static void blake3Compress(uint32_t out[16], const uint32_t cv[8], const uint32_t block[16],
                           uint64_t counter, uint32_t blockLength, uint32_t flags)
{
    uint32_t s[16];
    uint32_t m[16];
    memcpy(m, block, sizeof(m));
    for (int i = 0; i < 8; i++) s[i] = cv[i];
    for (int i = 0; i < 4; i++) s[8 + i] = kBLAKE3IV[i];
    s[12] = (uint32_t)counter;
    s[13] = (uint32_t)(counter >> 32);
    s[14] = blockLength;
    s[15] = flags;
    for (int round = 0; round < 7; round++) {
        BLAKE3_G(s, 0, 4, 8, 12, m[0], m[1]);
        BLAKE3_G(s, 1, 5, 9, 13, m[2], m[3]);
        BLAKE3_G(s, 2, 6, 10, 14, m[4], m[5]);
        BLAKE3_G(s, 3, 7, 11, 15, m[6], m[7]);
        BLAKE3_G(s, 0, 5, 10, 15, m[8], m[9]);
        BLAKE3_G(s, 1, 6, 11, 12, m[10], m[11]);
        BLAKE3_G(s, 2, 7, 8, 13, m[12], m[13]);
        BLAKE3_G(s, 3, 4, 9, 14, m[14], m[15]);
        if (round != 6) {
            uint32_t permuted[16];
            for (int i = 0; i < 16; i++) permuted[i] = m[kBLAKE3Permutation[i]];
            memcpy(m, permuted, sizeof(m));
        }
    }
    for (int i = 0; i < 8; i++) s[i] ^= s[i + 8];
    for (int i = 0; i < 8; i++) s[i + 8] ^= cv[i];
    memcpy(out, s, sizeof(s));
}

typedef struct {
    uint32_t cv[8];
    uint64_t chunkCounter;
    uint8_t buf[64];
    uint8_t bufLen;
    uint8_t blocksCompressed;
    uint8_t flags;
} OGBlake3ChunkState;

typedef struct {
    uint32_t key[8];
    OGBlake3ChunkState chunk;
    uint8_t cvStackLen;
    uint8_t cvStack[54 * 32];
} OGBlake3Hasher;

typedef struct {
    uint32_t inputCV[8];
    uint64_t counter;
    uint8_t block[64];
    uint8_t blockLen;
    uint8_t flags;
} OGBlake3Output;

static void blake3ChunkInit(OGBlake3ChunkState *chunk, const uint32_t key[8],
                            uint64_t counter, uint8_t flags)
{
    memcpy(chunk->cv, key, sizeof(chunk->cv));
    chunk->chunkCounter = counter;
    memset(chunk->buf, 0, sizeof(chunk->buf));
    chunk->bufLen = 0;
    chunk->blocksCompressed = 0;
    chunk->flags = flags;
}

static size_t blake3ChunkSize(const OGBlake3ChunkState *chunk)
{
    return (size_t)chunk->blocksCompressed * 64 + chunk->bufLen;
}

static void blake3LoadBlock(uint32_t words[16], const uint8_t block[64])
{
    for (int i = 0; i < 16; i++) {
        words[i] = (uint32_t)block[i * 4] |
                   ((uint32_t)block[i * 4 + 1] << 8) |
                   ((uint32_t)block[i * 4 + 2] << 16) |
                   ((uint32_t)block[i * 4 + 3] << 24);
    }
}

static void blake3StoreWords(uint8_t *bytes, const uint32_t *words, size_t length)
{
    for (size_t i = 0; i < length; i++) {
        bytes[i] = (uint8_t)(words[i / 4] >> ((i % 4) * 8));
    }
}

static void blake3ChunkUpdate(OGBlake3ChunkState *chunk, const void *input,
                              size_t length)
{
    const uint8_t *bytes = (const uint8_t *)input;
    while (length > 0) {
        if (chunk->bufLen == 64) {
            uint32_t block[16];
            uint32_t result[16];
            blake3LoadBlock(block, chunk->buf);
            uint32_t flags = chunk->flags;
            if (chunk->blocksCompressed == 0) flags |= BLAKE3_CHUNK_START;
            blake3Compress(result, chunk->cv, block, chunk->chunkCounter, 64, flags);
            memcpy(chunk->cv, result, sizeof(chunk->cv));
            chunk->blocksCompressed++;
            chunk->bufLen = 0;
        }
        size_t take = 64 - chunk->bufLen;
        if (take > length) take = length;
        memcpy(chunk->buf + chunk->bufLen, bytes, take);
        chunk->bufLen = (uint8_t)(chunk->bufLen + take);
        bytes += take;
        length -= take;
    }
}

static void blake3ChunkOutput(const OGBlake3ChunkState *chunk, OGBlake3Output *out)
{
    memcpy(out->inputCV, chunk->cv, sizeof(out->inputCV));
    out->counter = chunk->chunkCounter;
    out->blockLen = chunk->bufLen;
    out->flags = (uint8_t)(chunk->flags | BLAKE3_CHUNK_END);
    if (chunk->blocksCompressed == 0) out->flags |= BLAKE3_CHUNK_START;
    memset(out->block, 0, sizeof(out->block));
    memcpy(out->block, chunk->buf, chunk->bufLen);
}

static void blake3ParentOutput(const uint8_t left[32], const uint8_t right[32],
                               const uint32_t key[8], uint8_t flags, OGBlake3Output *out)
{
    memcpy(out->inputCV, key, sizeof(out->inputCV));
    out->counter = 0;
    out->blockLen = 64;
    out->flags = (uint8_t)(BLAKE3_PARENT | flags);
    memcpy(out->block, left, 32);
    memcpy(out->block + 32, right, 32);
}

static void blake3OutputChainingValue(const OGBlake3Output *out, uint8_t cv[32])
{
    uint32_t block[16];
    uint32_t result[16];
    blake3LoadBlock(block, out->block);
    blake3Compress(result, out->inputCV, block, out->counter, out->blockLen, out->flags);
    blake3StoreWords(cv, result, 32);
}

static void blake3OutputRoot(const OGBlake3Output *out, uint8_t *bytes, size_t length)
{
    uint32_t block[16];
    uint32_t result[16];
    blake3LoadBlock(block, out->block);
    blake3Compress(result, out->inputCV, block, out->counter, out->blockLen,
                   out->flags | BLAKE3_ROOT);
    if (length > 64) length = 64;
    blake3StoreWords(bytes, result, length);
}

static void blake3HasherInit(OGBlake3Hasher *hasher, const uint32_t key[8],
                             uint8_t flags)
{
    memcpy(hasher->key, key, sizeof(hasher->key));
    blake3ChunkInit(&hasher->chunk, key, 0, flags);
    hasher->cvStackLen = 0;
}

static void blake3HasherPushCV(OGBlake3Hasher *hasher, const uint8_t newCV[32],
                               uint64_t chunkCounter)
{
    uint8_t cv[32];
    memcpy(cv, newCV, sizeof(cv));
    uint64_t totalChunks = chunkCounter + 1;
    while ((totalChunks & 1) == 0) {
        uint8_t left[32];
        uint8_t parent[32];
        memcpy(left, hasher->cvStack + (size_t)(hasher->cvStackLen - 1) * 32, 32);
        hasher->cvStackLen--;
        OGBlake3Output output;
        blake3ParentOutput(left, cv, hasher->key, hasher->chunk.flags, &output);
        blake3OutputChainingValue(&output, parent);
        memcpy(cv, parent, sizeof(cv));
        totalChunks >>= 1;
    }
    memcpy(hasher->cvStack + (size_t)hasher->cvStackLen * 32, cv, 32);
    hasher->cvStackLen++;
}

static void blake3HasherUpdate(OGBlake3Hasher *hasher, const void *input,
                               size_t length)
{
    const uint8_t *bytes = (const uint8_t *)input;
    while (length > 0) {
        if (blake3ChunkSize(&hasher->chunk) == 1024) {
            OGBlake3Output output;
            uint8_t chunkCV[32];
            blake3ChunkOutput(&hasher->chunk, &output);
            blake3OutputChainingValue(&output, chunkCV);
            blake3HasherPushCV(hasher, chunkCV, hasher->chunk.chunkCounter);
            blake3ChunkInit(&hasher->chunk, hasher->key, hasher->chunk.chunkCounter + 1,
                            hasher->chunk.flags);
        }
        size_t take = 1024 - blake3ChunkSize(&hasher->chunk);
        if (take > length) take = length;
        blake3ChunkUpdate(&hasher->chunk, bytes, take);
        bytes += take;
        length -= take;
    }
}

static void blake3HasherFinalize(const OGBlake3Hasher *hasher, uint8_t *out,
                                 size_t outLength)
{
    OGBlake3Output output;
    blake3ChunkOutput(&hasher->chunk, &output);
    uint8_t cv[32];
    for (uint8_t i = hasher->cvStackLen; i > 0; i--) {
        blake3OutputChainingValue(&output, cv);
        OGBlake3Output parent;
        blake3ParentOutput(hasher->cvStack + (size_t)(i - 1) * 32, cv, hasher->key,
                           hasher->chunk.flags, &parent);
        output = parent;
    }
    blake3OutputRoot(&output, out, outLength);
}

int OGProxyBlake3Hash(const void *input, size_t inputLength,
                      uint8_t *out, size_t outLength)
{
    if (!out || outLength == 0 || outLength > 32) return 0;
    OGBlake3Hasher hasher;
    blake3HasherInit(&hasher, kBLAKE3IV, 0);
    blake3HasherUpdate(&hasher, input, inputLength);
    blake3HasherFinalize(&hasher, out, outLength);
    OGProxyWipe(&hasher, sizeof(hasher));
    return 1;
}

int OGProxyBlake3(const uint32_t cv[8], uint32_t flags, const void *input,
                  size_t inputLength, uint8_t *out, size_t outLength)
{
    if (!cv || !out || outLength == 0 || outLength > 32) return 0;
    OGBlake3Hasher hasher;
    blake3HasherInit(&hasher, cv, (uint8_t)flags);
    blake3HasherUpdate(&hasher, input, inputLength);
    blake3HasherFinalize(&hasher, out, outLength);
    OGProxyWipe(&hasher, sizeof(hasher));
    return 1;
}

int OGProxyBlake3DeriveKeyRaw(const void *context, size_t contextLength,
                              const void *material, size_t materialLength,
                              uint8_t *out, size_t outLength)
{
    if (!out || outLength == 0 || outLength > 32) return 0;
    if (contextLength != 0 && !context) return 0;
    if (materialLength != 0 && !material) return 0;
    uint8_t contextKey[32];
    if (!OGProxyBlake3(kBLAKE3IV, BLAKE3_DERIVE_KEY_CONTEXT, context, contextLength,
                       contextKey, sizeof(contextKey))) {
        return 0;
    }
    uint32_t words[8];
    for (int i = 0; i < 8; i++) {
        words[i] = (uint32_t)contextKey[i * 4] |
                   ((uint32_t)contextKey[i * 4 + 1] << 8) |
                   ((uint32_t)contextKey[i * 4 + 2] << 16) |
                   ((uint32_t)contextKey[i * 4 + 3] << 24);
    }
    int ok = OGProxyBlake3(words, BLAKE3_DERIVE_KEY_MATERIAL, material, materialLength,
                           out, outLength);
    OGProxyWipe(contextKey, sizeof(contextKey));
    OGProxyWipe(words, sizeof(words));
    return ok;
}

int OGProxyBlake3DeriveKey(const char *context, const void *material,
                           size_t materialLength, uint8_t *out, size_t outLength)
{
    if (!context) return 0;
    return OGProxyBlake3DeriveKeyRaw(context, strlen(context), material, materialLength,
                                     out, outLength);
}

int VLBLAKE3Hash(const void *data, size_t length, uint8_t out[32])
{
    return OGProxyBlake3Hash(data, length, out, 32);
}

int VLBLAKE3DeriveKey(const void *context, size_t contextLength,
                      const void *material, size_t materialLength, uint8_t out[32])
{
    return OGProxyBlake3DeriveKeyRaw(context, contextLength, material, materialLength,
                                     out, 32);
}

static void keccakF1600(uint64_t state[25])
{
    static const int rotations[24] = {
        1, 3, 6, 10, 15, 21, 28, 36, 45, 55, 2, 14,
        27, 41, 56, 8, 25, 43, 62, 18, 39, 61, 20, 44
    };
    static const int lanes[24] = {
        10, 7, 11, 17, 18, 3, 5, 16, 8, 21, 24, 4,
        15, 23, 19, 13, 12, 2, 20, 14, 22, 9, 6, 1
    };
    static const uint64_t rounds[24] = {
        0x0000000000000001ULL, 0x0000000000008082ULL, 0x800000000000808AULL,
        0x8000000080008000ULL, 0x000000000000808BULL, 0x0000000080000001ULL,
        0x8000000080008081ULL, 0x8000000000008009ULL, 0x000000000000008AULL,
        0x0000000000000088ULL, 0x0000000080008009ULL, 0x000000008000000AULL,
        0x000000008000808BULL, 0x800000000000008BULL, 0x8000000000008089ULL,
        0x8000000000008003ULL, 0x8000000000008002ULL, 0x8000000000000080ULL,
        0x000000000000800AULL, 0x800000008000000AULL, 0x8000000080008081ULL,
        0x8000000000008080ULL, 0x0000000080000001ULL, 0x8000000080008008ULL
    };
    for (int round = 0; round < 24; round++) {
        uint64_t column[5];
        for (int x = 0; x < 5; x++) {
            column[x] = state[x] ^ state[x + 5] ^ state[x + 10] ^ state[x + 15] ^ state[x + 20];
        }
        for (int x = 0; x < 5; x++) {
            uint64_t delta = column[(x + 4) % 5] ^
                             ((column[(x + 1) % 5] << 1) | (column[(x + 1) % 5] >> 63));
            for (int y = 0; y < 25; y += 5) state[y + x] ^= delta;
        }
        uint64_t current = state[1];
        for (int i = 0; i < 24; i++) {
            int lane = lanes[i];
            uint64_t next = state[lane];
            unsigned int shift = (unsigned int)rotations[i];
            state[lane] = (current << shift) | (current >> (64 - shift));
            current = next;
        }
        for (int y = 0; y < 25; y += 5) {
            uint64_t row[5];
            for (int x = 0; x < 5; x++) row[x] = state[y + x];
            for (int x = 0; x < 5; x++) {
                state[y + x] ^= (~row[(x + 1) % 5]) & row[(x + 2) % 5];
            }
        }
        state[0] ^= rounds[round];
    }
}

void OGProxySHAKE128Init(OGSHAKE128 *state, const uint8_t seed[16])
{
    if (!state) return;
    memset(state, 0, sizeof(*state));
    for (int i = 0; i < 16; i++) {
        state->state[i / 8] ^= (uint64_t)seed[i] << (8 * (i % 8));
    }
    state->state[16 / 8] ^= (uint64_t)0x1F << (8 * (16 % 8));
    state->state[167 / 8] ^= (uint64_t)0x80 << (8 * (167 % 8));
    keccakF1600(state->state);
    state->offset = 0;
}

static uint8_t shakeByte(OGSHAKE128 *state)
{
    if (state->offset >= 168) {
        keccakF1600(state->state);
        state->offset = 0;
    }
    uint8_t value = (uint8_t)((state->state[state->offset / 8] >>
                               (8 * (state->offset % 8))) & 0xFF);
    state->offset++;
    return value;
}

uint16_t OGProxySHAKE128Next16(OGSHAKE128 *state)
{
    uint8_t high = shakeByte(state);
    uint8_t low = shakeByte(state);
    return (uint16_t)(((uint16_t)high << 8) | low);
}

void OGProxyWipe(void *bytes, size_t length)
{
    if (bytes && length) crypto_wipe(bytes, length);
}

static void hmacSHA256Base(const uint8_t *data, size_t length, uint8_t out[32])
{
    unsigned int outLength = 32;
    HMAC(EVP_sha256(), "VMess AEAD KDF", 14, data, length, out, &outLength);
}

static void vmessKDFRec(const uint8_t *data, size_t length,
                        const char *const *labels, const size_t *labelLengths,
                        int labelCount, uint8_t out[32])
{
    if (labelCount == 0) {
        hmacSHA256Base(data, length, out);
        return;
    }
    uint8_t keyBlock[64];
    memset(keyBlock, 0, sizeof(keyBlock));
    size_t labelLength = labelLengths[labelCount - 1];
    if (labelLength > sizeof(keyBlock)) labelLength = sizeof(keyBlock);
    memcpy(keyBlock, labels[labelCount - 1], labelLength);
    for (int i = 0; i < 64; i++) keyBlock[i] ^= 0x36;
    uint8_t *inner = (uint8_t *)malloc(length + 64);
    if (!inner) {
        memset(out, 0, 32);
        return;
    }
    memcpy(inner, keyBlock, 64);
    if (length) memcpy(inner + 64, data, length);
    uint8_t middle[32];
    vmessKDFRec(inner, length + 64, labels, labelLengths, labelCount - 1, middle);
    free(inner);

    uint8_t *outer = (uint8_t *)malloc(96);
    if (!outer) {
        memset(out, 0, 32);
        OGProxyWipe(middle, sizeof(middle));
        OGProxyWipe(keyBlock, sizeof(keyBlock));
        return;
    }
    memset(outer, 0, 64);
    memcpy(outer, labels[labelCount - 1], labelLength);
    for (int i = 0; i < 64; i++) outer[i] ^= 0x5C;
    memcpy(outer + 64, middle, 32);
    vmessKDFRec(outer, 96, labels, labelLengths, labelCount - 1, out);
    free(outer);
    OGProxyWipe(middle, sizeof(middle));
    OGProxyWipe(keyBlock, sizeof(keyBlock));
}

void OGProxyKDF(const uint8_t *data, size_t dataLength,
                const char *const *labels, const size_t *labelLengths,
                int labelCount, uint8_t *out)
{
    vmessKDFRec(data, dataLength, labels, labelLengths, labelCount, out);
}

static int hmacSHA1(const uint8_t *key, size_t keyLength,
                    const uint8_t *data, size_t dataLength, uint8_t out[20])
{
    unsigned int outLength = 20;
    return HMAC(EVP_sha1(), key, (int)keyLength, data, dataLength, out, &outLength) != NULL;
}

static void hkdfSHA1(const uint8_t *salt, size_t saltLength,
                     const uint8_t *input, size_t inputLength,
                     const char *info, size_t infoLength,
                     uint8_t *out, size_t outLength)
{
    uint8_t prk[20];
    uint8_t block[20];
    size_t blockLength = 0;
    uint8_t counter = 1;
    if (!hmacSHA1(salt, saltLength, input, inputLength, prk)) goto done;
    while (outLength > 0) {
        uint8_t material[80];
        size_t materialLength = 0;
        if (blockLength) {
            memcpy(material, block, blockLength);
            materialLength += blockLength;
        }
        if (infoLength) {
            memcpy(material + materialLength, info, infoLength);
            materialLength += infoLength;
        }
        material[materialLength++] = counter;
        if (!hmacSHA1(prk, sizeof(prk), material, materialLength, block)) break;
        blockLength = sizeof(block);
        size_t take = outLength < sizeof(block) ? outLength : sizeof(block);
        memcpy(out, block, take);
        out += take;
        outLength -= take;
        counter++;
    }
done:
    OGProxyWipe(prk, sizeof(prk));
    OGProxyWipe(block, sizeof(block));
}

void OGProxyAESECBEncrypt(const uint8_t *key, int keyLength,
                          const uint8_t in[16], uint8_t out[16])
{
    AES_KEY schedule;
    AES_set_encrypt_key(key, keyLength * 8, &schedule);
    AES_encrypt(in, out, &schedule);
    OGProxyWipe(&schedule, sizeof(schedule));
}

void OGProxyAESECBDecrypt(const uint8_t *key, int keyLength,
                          const uint8_t in[16], uint8_t out[16])
{
    AES_KEY schedule;
    AES_set_decrypt_key(key, keyLength * 8, &schedule);
    AES_decrypt(in, out, &schedule);
    OGProxyWipe(&schedule, sizeof(schedule));
}

int OGProxyAEADSeal(int type, const uint8_t *key, size_t keyLength,
                    const uint8_t *nonce, const uint8_t *aad, size_t aadLength,
                    const uint8_t *plain, size_t plainLength, uint8_t *out)
{
    if (!key || !nonce || !out || !plain) return 0;
    if (type == 1) {
        if (keyLength != 16 && keyLength != 32) return 0;
        EVP_CIPHER_CTX *context = EVP_CIPHER_CTX_new();
        if (!context) return 0;
        int ok = 0;
        int length = 0;
        int total = 0;
        if (EVP_EncryptInit_ex(context, keyLength == 16 ? EVP_aes_128_gcm() : EVP_aes_256_gcm(),
                               NULL, NULL, NULL) == 1 &&
            EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) == 1 &&
            EVP_EncryptInit_ex(context, NULL, NULL, key, nonce) == 1) {
            if (aadLength == 0 || EVP_EncryptUpdate(context, NULL, &length, aad, (int)aadLength) == 1) {
                if ((plainLength == 0 ||
                     EVP_EncryptUpdate(context, out, &length, plain, (int)plainLength) == 1) &&
                    EVP_EncryptFinal_ex(context, out + plainLength, &length) == 1) {
                    total = (int)plainLength + length;
                    if (EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_GET_TAG, 16,
                                            out + total) == 1) {
                        ok = 1;
                    }
                }
            }
        }
        EVP_CIPHER_CTX_free(context);
        return ok;
    }
    if (type != 2 && type != 3) return 0;
    crypto_aead_ctx context;
    if (type == 3) {
        if (keyLength != 32) return 0;
        crypto_aead_init_x(&context, key, nonce);
    } else {
        if (keyLength != 32) return 0;
        crypto_aead_init_ietf(&context, key, nonce);
    }
    crypto_aead_write(&context, out, out + plainLength, aad, aadLength,
                      plain, plainLength);
    crypto_wipe(&context, sizeof(context));
    return 1;
}

int OGProxyAEADOpen(int type, const uint8_t *key, size_t keyLength,
                    const uint8_t *nonce, const uint8_t *aad, size_t aadLength,
                    const uint8_t *cipher, size_t cipherLength, uint8_t *out)
{
    if (!key || !nonce || !cipher || !out || cipherLength < 16) return 0;
    size_t payloadLength = cipherLength - 16;
    if (type == 1) {
        if (keyLength != 16 && keyLength != 32) return 0;
        EVP_CIPHER_CTX *context = EVP_CIPHER_CTX_new();
        if (!context) return 0;
        int ok = 0;
        int length = 0;
        int total = 0;
        if (EVP_DecryptInit_ex(context, keyLength == 16 ? EVP_aes_128_gcm() : EVP_aes_256_gcm(),
                               NULL, NULL, NULL) == 1 &&
            EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_IVLEN, 12, NULL) == 1 &&
            EVP_DecryptInit_ex(context, NULL, NULL, key, nonce) == 1) {
            if (aadLength == 0 || EVP_DecryptUpdate(context, NULL, &length, aad, (int)aadLength) == 1) {
                if ((payloadLength == 0 ||
                     EVP_DecryptUpdate(context, out, &length, cipher, (int)payloadLength) == 1) &&
                    EVP_CIPHER_CTX_ctrl(context, EVP_CTRL_GCM_SET_TAG, 16,
                                        (void *)(cipher + payloadLength)) == 1 &&
                    EVP_DecryptFinal_ex(context, out + payloadLength, &length) == 1) {
                    total = (int)payloadLength + length;
                    (void)total;
                    ok = 1;
                }
            }
        }
        EVP_CIPHER_CTX_free(context);
        return ok;
    }
    if (type != 2 && type != 3) return 0;
    crypto_aead_ctx context;
    if (type == 3) {
        if (keyLength != 32) return 0;
        crypto_aead_init_x(&context, key, nonce);
    } else {
        if (keyLength != 32) return 0;
        crypto_aead_init_ietf(&context, key, nonce);
    }
    int result = crypto_aead_read(&context, out, cipher + payloadLength,
                                  aad, aadLength, cipher, payloadLength);
    crypto_wipe(&context, sizeof(context));
    return result == 0;
}

int OGSSValidateOptions(const OGProxyOptions *options, OGSSKeyMaterial *material)
{
    if (!options || !material) return 0;
    memset(material, 0, sizeof(*material));
    int method = options->method;
    if (method < 1 || method > 7) return 0;
    int keyLength = (method == 1 || method == 5) ? 16 : 32;
    int is2022 = method >= 5 && method <= 7;
    material->is2022 = is2022;
    material->keyLen = keyLength;
    const char *password = options->password;
    size_t passwordLength = strnlen(password, 512);
    if (!is2022) {
        uint8_t digest[16];
        uint8_t buffer[16 + 512];
        MD5((const unsigned char *)password, passwordLength, digest);
        size_t written = 0;
        while (written < (size_t)keyLength) {
            size_t take = (size_t)keyLength - written;
            if (take > 16) take = 16;
            memcpy(material->keys[0] + written, digest, take);
            written += take;
            if (written >= (size_t)keyLength) break;
            memcpy(buffer, digest, 16);
            memcpy(buffer + 16, password, passwordLength);
            MD5(buffer, 16 + passwordLength, digest);
        }
        material->count = 1;
        OGProxyWipe(digest, sizeof(digest));
        OGProxyWipe(buffer, sizeof(buffer));
        return 1;
    }
    if (passwordLength == 0 || strnlen(password, 512) != passwordLength) return 0;
    size_t position = 0;
    while (position < passwordLength) {
        size_t end = position;
        while (end < passwordLength && password[end] != ':') end++;
        size_t tokenLength = end - position;
        if (tokenLength == 0) break;
        if (material->count >= OGSS_MAX_KEYS) return 0;
        uint8_t decoded[96];
        size_t decodedLength = 0;
        if (!VLDecodeBase64Bytes(password + position, tokenLength, decoded,
                                 sizeof(decoded), &decodedLength)) {
            OGProxyWipe(decoded, sizeof(decoded));
            return 0;
        }
        if (decodedLength < (size_t)keyLength) {
            OGProxyWipe(decoded, sizeof(decoded));
            return 0;
        }
        uint8_t *selected = decoded;
        uint8_t hashed[32];
        if (decodedLength > (size_t)keyLength) {
            SHA256(decoded, decodedLength, hashed);
            selected = hashed;
        }
        memcpy(material->keys[material->count], selected, (size_t)keyLength);
        if (!OGProxyBlake3(kBLAKE3IV, 0, selected, (size_t)keyLength,
                           material->salts[material->count], 16)) {
            OGProxyWipe(decoded, sizeof(decoded));
            OGProxyWipe(hashed, sizeof(hashed));
            return 0;
        }
        OGProxyWipe(hashed, sizeof(hashed));
        OGProxyWipe(decoded, sizeof(decoded));
        material->count++;
        if (end < passwordLength && password[end] == ':') {
            position = end + 1;
            if (position >= passwordLength) break;
        } else {
            break;
        }
    }
    if (material->count == 0) return 0;
    if (method == 7 && material->count < 2) return 0;
    return 1;
}

void OGSSContextInit(int method, const OGSSKeyMaterial *material,
                     const uint8_t *salt, size_t saltLength, OGSSAEADContext *context)
{
    if (!material || !context) return;
    memset(context, 0, sizeof(*context));
    int type = 1;
    if (method == 3) type = 2;
    else if (method == 4) type = 3;
    context->type = type;
    context->keyLen = material->keyLen;
    context->nonceLen = (type == 3) ? 24 : 12;
    if (material->is2022) {
        int index = material->count > 0 ? material->count - 1 : 0;
        uint8_t input[64];
        memcpy(input, material->keys[index], (size_t)material->keyLen);
        if (saltLength > 32) saltLength = 32;
        if (salt && saltLength) memcpy(input + material->keyLen, salt, saltLength);
        OGProxyBlake3DeriveKey("shadowsocks 2022 session subkey", input,
                               (size_t)material->keyLen + saltLength,
                               context->key, (size_t)material->keyLen);
        OGProxyWipe(input, sizeof(input));
    } else {
        hkdfSHA1(salt, saltLength, material->keys[0], (size_t)material->keyLen,
                 "ss-subkey", 9, context->key, (size_t)material->keyLen);
    }
}

int OGSSAEADSeal(const OGSSAEADContext *context, const uint8_t *nonce,
                 const uint8_t *aad, size_t aadLength,
                 const uint8_t *plain, size_t plainLength, uint8_t *out)
{
    if (!context) return 0;
    return OGProxyAEADSeal(context->type, context->key, (size_t)context->keyLen,
                           nonce, aad, aadLength, plain, plainLength, out);
}

int OGSSAEADOpen(const OGSSAEADContext *context, const uint8_t *nonce,
                 const uint8_t *aad, size_t aadLength,
                 const uint8_t *cipher, size_t cipherLength, uint8_t *out)
{
    if (!context) return 0;
    return OGProxyAEADOpen(context->type, context->key, (size_t)context->keyLen,
                           nonce, aad, aadLength, cipher, cipherLength, out);
}

int OGProxySHA224Hex(const char *password, char out[57])
{
    if (!password || !out) return 0;
    unsigned char digest[SHA224_DIGEST_LENGTH];
    SHA224((const unsigned char *)password, strlen(password), digest);
    static const char hex[] = "0123456789abcdef";
    for (int i = 0; i < SHA224_DIGEST_LENGTH; i++) {
        out[i * 2] = hex[(digest[i] >> 4) & 0x0F];
        out[i * 2 + 1] = hex[digest[i] & 0x0F];
    }
    out[56] = 0;
    return 1;
}

int OGProxyBase64Decode(const char *text, size_t length, uint8_t *out,
                        size_t capacity, size_t *written)
{
    return VLDecodeBase64Bytes(text, length, out, capacity, written);
}
