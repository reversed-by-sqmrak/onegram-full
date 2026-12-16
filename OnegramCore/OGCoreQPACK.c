#include "OGCoreQPACK.h"

#include "OGCoreHuffman.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct OGQPACKStaticField {
    const char *name;
    const char *value;
} OGQPACKStaticField;

static const OGQPACKStaticField k_qpack_static_table[99] = {
    {":authority", ""},
    {":path", "/"},
    {"age", "0"},
    {"content-disposition", ""},
    {"content-length", "0"},
    {"cookie", ""},
    {"date", ""},
    {"etag", ""},
    {"if-modified-since", ""},
    {"if-none-match", ""},
    {"last-modified", ""},
    {"link", ""},
    {"location", ""},
    {"referer", ""},
    {"set-cookie", ""},
    {":method", "CONNECT"},
    {":method", "DELETE"},
    {":method", "GET"},
    {":method", "HEAD"},
    {":method", "OPTIONS"},
    {":method", "POST"},
    {":method", "PUT"},
    {":scheme", "http"},
    {":scheme", "https"},
    {":status", "103"},
    {":status", "200"},
    {":status", "304"},
    {":status", "404"},
    {":status", "503"},
    {"accept", "*/*"},
    {"accept", "application/dns-message"},
    {"accept-encoding", "gzip, deflate, br"},
    {"accept-ranges", "bytes"},
    {"access-control-allow-headers", "cache-control"},
    {"access-control-allow-headers", "content-type"},
    {"access-control-allow-origin", "*"},
    {"cache-control", "max-age=0"},
    {"cache-control", "max-age=2592000"},
    {"cache-control", "max-age=604800"},
    {"cache-control", "no-cache"},
    {"cache-control", "no-store"},
    {"cache-control", "public, max-age=31536000"},
    {"content-encoding", "br"},
    {"content-encoding", "gzip"},
    {"content-type", "application/dns-message"},
    {"content-type", "application/javascript"},
    {"content-type", "application/json"},
    {"content-type", "application/x-www-form-urlencoded"},
    {"content-type", "image/gif"},
    {"content-type", "image/jpeg"},
    {"content-type", "image/png"},
    {"content-type", "text/css"},
    {"content-type", "text/html; charset=utf-8"},
    {"content-type", "text/plain"},
    {"content-type", "text/plain;charset=utf-8"},
    {"range", "bytes=0-"},
    {"strict-transport-security", "max-age=31536000"},
    {"strict-transport-security", "max-age=31536000; includesubdomains"},
    {"strict-transport-security", "max-age=31536000; includesubdomains; preload"},
    {"vary", "accept-encoding"},
    {"vary", "origin"},
    {"x-content-type-options", "nosniff"},
    {"x-xss-protection", "1; mode=block"},
    {":status", "100"},
    {":status", "204"},
    {":status", "206"},
    {":status", "302"},
    {":status", "400"},
    {":status", "403"},
    {":status", "421"},
    {":status", "425"},
    {":status", "500"},
    {"accept-language", ""},
    {"access-control-allow-credentials", "FALSE"},
    {"access-control-allow-credentials", "TRUE"},
    {"access-control-allow-headers", "*"},
    {"access-control-allow-methods", "get"},
    {"access-control-allow-methods", "get, post, options"},
    {"access-control-allow-methods", "options"},
    {"access-control-expose-headers", "content-length"},
    {"access-control-request-headers", "content-type"},
    {"access-control-request-method", "get"},
    {"access-control-request-method", "post"},
    {"alt-svc", "clear"},
    {"authorization", ""},
    {"content-security-policy", "script-src 'none'; object-src 'none'; base-uri 'none'"},
    {"early-data", "1"},
    {"expect-ct", ""},
    {"forwarded", ""},
    {"if-range", ""},
    {"origin", ""},
    {"purpose", "prefetch"},
    {"server", ""},
    {"timing-allow-origin", "*"},
    {"upgrade-insecure-requests", "1"},
    {"user-agent", ""},
    {"x-forwarded-for", ""},
    {"x-frame-options", "deny"},
    {"x-frame-options", "sameorigin"}
};

static size_t qpack_put_int(uint8_t *out, unsigned bits, uint8_t prefix, uint64_t value)
{
    uint64_t max = (1ULL << bits) - 1;
    size_t length = 0;

    if (value < max) {
        out[0] = (uint8_t)(prefix | value);
        return 1;
    }
    out[length++] = (uint8_t)(prefix | max);
    value -= max;
    do {
        uint8_t byte = (uint8_t)(value & 0x7F);

        value >>= 7;
        if (value != 0)
            byte |= 0x80;
        out[length++] = byte;
    } while (value != 0);
    return length;
}

static int qpack_get_int(const uint8_t *data, uint32_t length, uint32_t *pos, unsigned bits, uint64_t *out)
{
    uint64_t max = (1ULL << bits) - 1;
    uint64_t value;
    unsigned shift = 0;
    uint8_t first;

    if (*pos >= length)
        return 0;
    first = data[(*pos)++];
    value = first & max;
    if (value == max) {
        for (;;) {
            uint8_t byte;

            if (*pos >= length || shift > 55)
                return 0;
            byte = data[(*pos)++];
            value += (uint64_t)(byte & 0x7F) << shift;
            if ((byte & 0x80) == 0)
                break;
            shift += 7;
        }
    }
    *out = value;
    return 1;
}

int OGQPACKInteger(uint8_t *out, uint8_t prefix, unsigned prefix_bits, uint64_t value)
{
    return (int)qpack_put_int(out, prefix_bits, prefix, value);
}

int OGQPACKIndexed(uint8_t *out, uint32_t index)
{
    return (int)qpack_put_int(out, 6, 0xC0, index);
}

size_t OGQPACKLiteral(uint8_t *out, const char *name, const char *value)
{
    size_t name_len = strlen(name);
    size_t value_len = strlen(value);
    size_t pos = qpack_put_int(out, 3, 0x20, name_len);

    memcpy(out + pos, name, name_len);
    pos += name_len;
    pos += qpack_put_int(out + pos, 7, 0, value_len);
    memcpy(out + pos, value, value_len);
    return pos + value_len;
}

size_t OGQPACKNameReference(uint8_t *out, uint32_t index, const char *value)
{
    size_t value_len = strlen(value);
    size_t pos = qpack_put_int(out, 4, 0x50, index);

    pos += qpack_put_int(out + pos, 7, 0, value_len);
    memcpy(out + pos, value, value_len);
    return pos + value_len;
}

int OGQPACKReadString(const uint8_t *data, uint32_t length, uint32_t *pos, unsigned prefix_bits, char *out, uint32_t out_cap)
{
    uint64_t max = (1ULL << prefix_bits) - 1;
    uint64_t string_len;
    unsigned shift = 0;
    uint8_t first;

    if (*pos >= length || out_cap == 0)
        return 0;
    first = data[(*pos)++];
    string_len = first & max;
    if (string_len == max) {
        for (;;) {
            uint8_t byte;

            if (*pos >= length || shift > 55)
                return 0;
            byte = data[(*pos)++];
            string_len += (uint64_t)(byte & 0x7F) << shift;
            if ((byte & 0x80) == 0)
                break;
            shift += 7;
        }
    }
    if (string_len > (uint64_t)(length - *pos))
        return 0;
    if (first & (1u << prefix_bits)) {
        size_t decoded_len = 0;

        if (!OGCoreHuffmanDecode(data + *pos, (size_t)string_len, (uint8_t *)out, out_cap - 1, &decoded_len))
            return 0;
        out[decoded_len] = 0;
        *pos += (uint32_t)string_len;
        return 1;
    }
    if (string_len >= out_cap)
        return 0;
    memcpy(out, data + *pos, (size_t)string_len);
    out[string_len] = 0;
    *pos += (uint32_t)string_len;
    return 1;
}

int OGQPACKDecode(const uint8_t *data, uint32_t length, OGQPACKFieldCallback callback, void *context)
{
    uint32_t pos = 0;
    uint64_t value;
    uint32_t buffer_size;
    char *name_buffer;
    char *value_buffer;
    int result = 0;

    if (length == 0)
        return 0;
    if (!qpack_get_int(data, length, &pos, 8, &value))
        return 0;
    if (value != 0 || pos >= length)
        return 0;
    if (!qpack_get_int(data, length, &pos, 7, &value))
        return 0;
    buffer_size = 2 * length + 128;
    name_buffer = (char *)malloc(buffer_size);
    value_buffer = (char *)malloc(buffer_size);
    if (name_buffer == NULL || value_buffer == NULL) {
        free(name_buffer);
        free(value_buffer);
        return 0;
    }
    result = 1;
    while (pos < length) {
        uint8_t first = data[pos];
        const char *name = NULL;
        const char *value_string = NULL;

        result = 0;
        if (first & 0x80) {
            uint64_t index;

            if ((first & 0x40) == 0)
                break;
            if (!qpack_get_int(data, length, &pos, 6, &index))
                break;
            if (index >= 99)
                break;
            snprintf(value_buffer, buffer_size, "%s", k_qpack_static_table[index].value);
            value_string = value_buffer;
            name = k_qpack_static_table[index].name;
        } else if (first & 0x40) {
            uint64_t index;

            if ((first & 0x10) == 0)
                break;
            if (!qpack_get_int(data, length, &pos, 4, &index))
                break;
            if (index >= 99)
                break;
            if (!OGQPACKReadString(data, length, &pos, 7, value_buffer, buffer_size))
                break;
            value_string = value_buffer;
            name = k_qpack_static_table[index].name;
        } else {
            if ((first & 0x20) == 0)
                break;
            if (!OGQPACKReadString(data, length, &pos, 3, name_buffer, buffer_size))
                break;
            if (!OGQPACKReadString(data, length, &pos, 7, value_buffer, buffer_size))
                break;
            name = name_buffer;
            value_string = value_buffer;
        }
        if (callback == NULL)
            break;
        result = callback(context, name, value_string);
        if (result == 0)
            break;
    }
    free(name_buffer);
    free(value_buffer);
    return result;
}
