#ifndef OG_PROXY_INTERNAL_H
#define OG_PROXY_INTERNAL_H

#include "OGProxy.h"
#include <stdint.h>
#include <stddef.h>

#define OGSS_MAX_KEYS 8

typedef struct {
    int is2022;
    int keyLen;
    int count;
    uint8_t keys[OGSS_MAX_KEYS][32];
    uint8_t salts[OGSS_MAX_KEYS][16];
} OGSSKeyMaterial;

typedef struct {
    int type;
    int keyLen;
    int nonceLen;
    uint8_t key[32];
} OGSSAEADContext;

typedef struct {
    uint64_t state[25];
    unsigned int offset;
} OGSHAKE128;

void OGProxyWipe(void *bytes, size_t length);
int OGSSValidateOptions(const OGProxyOptions *options, OGSSKeyMaterial *material);
void OGSSContextInit(int method, const OGSSKeyMaterial *material,
                     const uint8_t *salt, size_t saltLength, OGSSAEADContext *context);
int OGSSAEADSeal(const OGSSAEADContext *context, const uint8_t *nonce,
                 const uint8_t *aad, size_t aadLength,
                 const uint8_t *plain, size_t plainLength, uint8_t *out);
int OGSSAEADOpen(const OGSSAEADContext *context, const uint8_t *nonce,
                 const uint8_t *aad, size_t aadLength,
                 const uint8_t *cipher, size_t cipherLength, uint8_t *out);
int OGProxyAEADSeal(int type, const uint8_t *key, size_t keyLength,
                    const uint8_t *nonce, const uint8_t *aad, size_t aadLength,
                    const uint8_t *plain, size_t plainLength, uint8_t *out);
int OGProxyAEADOpen(int type, const uint8_t *key, size_t keyLength,
                    const uint8_t *nonce, const uint8_t *aad, size_t aadLength,
                    const uint8_t *cipher, size_t cipherLength, uint8_t *out);
int OGProxyBlake3Hash(const void *input, size_t inputLength,
                      uint8_t *out, size_t outLength);
int OGProxyBlake3(const uint32_t cv[8], uint32_t flags, const void *input,
                  size_t inputLength, uint8_t *out, size_t outLength);
int OGProxyBlake3DeriveKeyRaw(const void *context, size_t contextLength,
                              const void *material, size_t materialLength,
                              uint8_t *out, size_t outLength);
int OGProxyBlake3DeriveKey(const char *context, const void *material,
                           size_t materialLength, uint8_t *out, size_t outLength);
void OGProxySHAKE128Init(OGSHAKE128 *state, const uint8_t seed[16]);
uint16_t OGProxySHAKE128Next16(OGSHAKE128 *state);
void OGProxyKDF(const uint8_t *data, size_t dataLength,
                const char *const *labels, const size_t *labelLengths,
                int labelCount, uint8_t *out);
void OGProxyAESECBEncrypt(const uint8_t *key, int keyLength,
                          const uint8_t in[16], uint8_t out[16]);
void OGProxyAESECBDecrypt(const uint8_t *key, int keyLength,
                          const uint8_t in[16], uint8_t out[16]);
int OGProxySHA224Hex(const char *password, char out[57]);
int OGProxyBase64Decode(const char *text, size_t length, uint8_t *out, size_t capacity, size_t *written);

#endif
