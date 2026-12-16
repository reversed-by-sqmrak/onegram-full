#ifndef OGCORE_HPACK_H
#define OGCORE_HPACK_H

#include <stddef.h>
#include <stdint.h>

typedef struct OGCoreHPACKDecoder OGCoreHPACKDecoder;

typedef int (*OGCoreHPACKFieldCallback)(void *context, const char *name, size_t name_len, const char *value, size_t value_len);

OGCoreHPACKDecoder *OGCoreHPACKDecoderCreate(size_t max_table_size);
void OGCoreHPACKDecoderDestroy(OGCoreHPACKDecoder *decoder);
int OGCoreHPACKEncodeField(uint8_t *out, size_t capacity, const void *name, size_t name_len, const void *value, size_t value_len);
int OGCoreHPACKDecode(OGCoreHPACKDecoder *decoder, const uint8_t *data, size_t length, OGCoreHPACKFieldCallback callback, void *context);

#endif
