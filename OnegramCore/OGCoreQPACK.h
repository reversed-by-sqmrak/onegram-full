#ifndef OGCORE_QPACK_H
#define OGCORE_QPACK_H

#include <stddef.h>
#include <stdint.h>

typedef int (*OGQPACKFieldCallback)(void *context, const char *name, const char *value);

int OGQPACKInteger(uint8_t *out, uint8_t prefix, unsigned prefix_bits, uint64_t value);
int OGQPACKIndexed(uint8_t *out, uint32_t index);
size_t OGQPACKLiteral(uint8_t *out, const char *name, const char *value);
size_t OGQPACKNameReference(uint8_t *out, uint32_t index, const char *value);
int OGQPACKReadString(const uint8_t *data, uint32_t length, uint32_t *pos, unsigned prefix_bits, char *out, uint32_t out_cap);
int OGQPACKDecode(const uint8_t *data, uint32_t length, OGQPACKFieldCallback callback, void *context);

#endif
