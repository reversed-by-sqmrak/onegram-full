#ifndef OGCORE_HUFFMAN_H
#define OGCORE_HUFFMAN_H

#include <stddef.h>
#include <stdint.h>

int OGCoreHuffmanDecode(const uint8_t *data, size_t data_len, uint8_t *out, size_t out_cap, size_t *out_len);
size_t OGCoreHuffmanEncodedLength(const uint8_t *data, size_t data_len);

#endif
