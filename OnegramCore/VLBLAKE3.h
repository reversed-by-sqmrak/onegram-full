#ifndef VL_BLAKE3_H
#define VL_BLAKE3_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

int VLBLAKE3Hash(const void *data, size_t length, uint8_t out[32]);
int VLBLAKE3DeriveKey(const void *context, size_t contextLength,
                      const void *material, size_t materialLength,
                      uint8_t out[32]);

#ifdef __cplusplus
}
#endif

#endif
