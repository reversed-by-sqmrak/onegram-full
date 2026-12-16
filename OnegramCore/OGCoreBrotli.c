#include "OGCoreBrotli.h"

#include <brotli/decode.h>

int OGCoreBrotliDecode(const void *input, size_t input_len, void *output, size_t output_len)
{
    size_t decoded_size = output_len;
    BrotliDecoderResult result = BrotliDecoderDecompress(input_len, (const uint8_t *)input, &decoded_size, (uint8_t *)output);

    return result == BROTLI_DECODER_RESULT_SUCCESS && decoded_size == output_len ? 1 : 0;
}
