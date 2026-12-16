#ifndef OGCORE_BROTLI_H
#define OGCORE_BROTLI_H

#include <stddef.h>

int OGCoreBrotliDecode(const void *input, size_t input_len, void *output, size_t output_len);

#endif
