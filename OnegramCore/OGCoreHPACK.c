#include "OGCoreHPACK.h"

#include "OGCoreHuffman.h"

#include <stdlib.h>
#include <string.h>

typedef struct OGCoreHPACKEntry {
    char *name;
    size_t name_len;
    char *value;
    size_t value_len;
} OGCoreHPACKEntry;

struct OGCoreHPACKDecoder {
    OGCoreHPACKEntry *entries;
    uint32_t count;
    uint32_t capacity;
    uint32_t table_size;
    uint32_t max_size;
    uint32_t max_allowed;
};

typedef struct OGCoreHPACKStaticField {
    const char *name;
    const char *value;
} OGCoreHPACKStaticField;

static const OGCoreHPACKStaticField k_hpack_static_table[61] = {
    {":authority", ""},
    {":method", "GET"},
    {":method", "POST"},
    {":path", "/"},
    {":path", "/index.html"},
    {":scheme", "http"},
    {":scheme", "https"},
    {":status", "200"},
    {":status", "204"},
    {":status", "206"},
    {":status", "304"},
    {":status", "400"},
    {":status", "404"},
    {":status", "500"},
    {"accept-charset", ""},
    {"accept-encoding", "gzip, deflate"},
    {"accept-language", ""},
    {"accept-ranges", ""},
    {"accept", ""},
    {"access-control-allow-origin", ""},
    {"age", ""},
    {"allow", ""},
    {"authorization", ""},
    {"cache-control", ""},
    {"content-disposition", ""},
    {"content-encoding", ""},
    {"content-language", ""},
    {"content-length", ""},
    {"content-location", ""},
    {"content-range", ""},
    {"content-type", ""},
    {"cookie", ""},
    {"date", ""},
    {"etag", ""},
    {"expect", ""},
    {"expires", ""},
    {"from", ""},
    {"host", ""},
    {"if-match", ""},
    {"if-modified-since", ""},
    {"if-none-match", ""},
    {"if-range", ""},
    {"if-unmodified-since", ""},
    {"last-modified", ""},
    {"link", ""},
    {"location", ""},
    {"max-forwards", ""},
    {"proxy-authenticate", ""},
    {"proxy-authorization", ""},
    {"range", ""},
    {"referer", ""},
    {"refresh", ""},
    {"retry-after", ""},
    {"server", ""},
    {"set-cookie", ""},
    {"strict-transport-security", ""},
    {"transfer-encoding", ""},
    {"user-agent", ""},
    {"vary", ""},
    {"via", ""},
    {"www-authenticate", ""}
};

static int hpack_put_int(uint8_t *out, size_t capacity, size_t *pos, unsigned bits, uint8_t prefix, uint64_t value)
{
    uint64_t max = (1ULL << bits) - 1;
    uint8_t byte;

    if (*pos >= capacity)
        return 0;
    if (value < max) {
        out[(*pos)++] = (uint8_t)(prefix | value);
        return 1;
    }
    out[(*pos)++] = (uint8_t)(prefix | max);
    value -= max;
    do {
        if (*pos >= capacity)
            return 0;
        byte = (uint8_t)(value & 0x7F);
        value >>= 7;
        if (value != 0)
            byte |= 0x80;
        out[(*pos)++] = byte;
    } while (value != 0);
    return 1;
}

static int hpack_get_int(const uint8_t *data, size_t length, size_t *pos, unsigned bits, uint32_t *out)
{
    uint32_t max = (1u << bits) - 1;
    uint32_t value;
    unsigned shift = 0;
    uint8_t byte;

    if (*pos >= length)
        return 0;
    byte = data[(*pos)++];
    value = byte & max;
    if (value < max) {
        *out = value;
        return 1;
    }
    for (;;) {
        if (*pos >= length || shift > 28)
            return 0;
        byte = data[(*pos)++];
        value += (uint32_t)(byte & 0x7F) << shift;
        if ((byte & 0x80) == 0)
            break;
        shift += 7;
    }
    *out = value;
    return 1;
}

static int hpack_read_string(const uint8_t *data, size_t length, size_t *pos, char **out, size_t *out_len)
{
    size_t encoded_len;
    uint8_t first;
    unsigned shift = 0;
    char *buffer;
    size_t decoded_len = 0;

    if (*pos >= length)
        return 0;
    first = data[(*pos)++];
    encoded_len = first & 0x7F;
    if (encoded_len == 127) {
        for (;;) {
            uint8_t byte;

            if (*pos >= length || shift > 28)
                return 0;
            byte = data[(*pos)++];
            encoded_len += (size_t)(byte & 0x7F) << shift;
            shift += 7;
            if ((byte & 0x80) == 0)
                break;
        }
    }
    if (encoded_len > length - *pos)
        return 0;
    if (first & 0x80) {
        size_t max_decoded = 8 * encoded_len / 5 + 1;

        buffer = (char *)malloc(max_decoded + 1);
        if (buffer == NULL)
            return 0;
        if (encoded_len != 0) {
            if (!OGCoreHuffmanDecode(data + *pos, encoded_len, (uint8_t *)buffer, max_decoded, &decoded_len)) {
                free(buffer);
                return 0;
            }
        }
        buffer[decoded_len] = 0;
        *pos += encoded_len;
        *out = buffer;
        *out_len = decoded_len;
        return 1;
    }
    buffer = (char *)malloc(encoded_len + 1);
    if (buffer == NULL)
        return 0;
    if (encoded_len != 0)
        memcpy(buffer, data + *pos, encoded_len);
    buffer[encoded_len] = 0;
    *pos += encoded_len;
    *out = buffer;
    *out_len = encoded_len;
    return 1;
}

static void hpack_evict_one(OGCoreHPACKDecoder *decoder)
{
    OGCoreHPACKEntry *entry;

    if (decoder->count == 0)
        return;
    entry = &decoder->entries[decoder->count - 1];
    if (decoder->table_size >= entry->name_len + entry->value_len + 32)
        decoder->table_size -= (uint32_t)(entry->name_len + entry->value_len + 32);
    else
        decoder->table_size = 0;
    free(entry->name);
    free(entry->value);
    memset(entry, 0, sizeof(*entry));
    --decoder->count;
}

static void hpack_evict_all(OGCoreHPACKDecoder *decoder)
{
    while (decoder->count != 0)
        hpack_evict_one(decoder);
}

static int hpack_static_name(uint32_t index, const char **name, size_t *name_len, const char **value, size_t *value_len)
{
    const OGCoreHPACKStaticField *field;

    if (index == 0 || index > 61)
        return 0;
    field = &k_hpack_static_table[index - 1];
    if (name != NULL)
        *name = field->name;
    if (name_len != NULL)
        *name_len = strlen(field->name);
    if (value != NULL)
        *value = field->value;
    if (value_len != NULL)
        *value_len = strlen(field->value);
    return 1;
}

OGCoreHPACKDecoder *OGCoreHPACKDecoderCreate(size_t max_table_size)
{
    OGCoreHPACKDecoder *decoder = (OGCoreHPACKDecoder *)calloc(1, sizeof(*decoder));

    if (decoder == NULL)
        return NULL;
    decoder->max_size = (uint32_t)max_table_size;
    decoder->max_allowed = (uint32_t)max_table_size;
    return decoder;
}

void OGCoreHPACKDecoderDestroy(OGCoreHPACKDecoder *decoder)
{
    if (decoder == NULL)
        return;
    hpack_evict_all(decoder);
    free(decoder->entries);
    free(decoder);
}

int OGCoreHPACKEncodeField(uint8_t *out, size_t capacity, const void *name, size_t name_len, const void *value, size_t value_len)
{
    size_t pos = 0;

    if (out == NULL || capacity < 2)
        return 0;
    out[pos++] = 0;
    if (!hpack_put_int(out, capacity, &pos, 7, 0, name_len))
        return 0;
    if (name_len > capacity - pos)
        return 0;
    memcpy(out + pos, name, name_len);
    pos += name_len;
    if (!hpack_put_int(out, capacity, &pos, 7, 0, value_len))
        return 0;
    if (value_len > capacity - pos)
        return 0;
    memcpy(out + pos, value, value_len);
    pos += value_len;
    return (int)pos;
}

int OGCoreHPACKDecode(OGCoreHPACKDecoder *decoder, const uint8_t *data, size_t length, OGCoreHPACKFieldCallback callback, void *context)
{
    size_t pos = 0;
    int decoded_any = 0;

    if (length == 0)
        return 1;
    while (pos < length) {
        uint8_t first = data[pos];
        uint32_t index;

        if (first & 0x80) {
            const char *name;
            const char *value;
            size_t name_len;
            size_t value_len;

            if (!hpack_get_int(data, length, &pos, 7, &index) || index == 0)
                return 0;
            if (index <= 61) {
                if (!hpack_static_name(index, &name, &name_len, &value, &value_len))
                    return 0;
            } else {
                uint32_t dynamic = index - 62;
                if (dynamic >= decoder->count)
                    return 0;
                name = decoder->entries[dynamic].name;
                name_len = decoder->entries[dynamic].name_len;
                value = decoder->entries[dynamic].value;
                value_len = decoder->entries[dynamic].value_len;
            }
            if (callback != NULL && callback(context, name, name_len, value, value_len) == 0)
                return 0;
            decoded_any = 1;
        } else if ((first & 0xE0) == 0x20) {
            uint32_t new_size;

            if (decoded_any || !hpack_get_int(data, length, &pos, 5, &new_size))
                return 0;
            if (new_size > decoder->max_allowed)
                return 0;
            decoder->max_size = new_size;
            while (decoder->count != 0 && decoder->table_size > decoder->max_size)
                hpack_evict_one(decoder);
            decoded_any = 0;
        } else {
            unsigned prefix_bits = (first & 0xC0) == 0x40 ? 6 : 4;
            int incremental = (first & 0xC0) == 0x40;
            char *name = NULL;
            size_t name_len = 0;
            char *value = NULL;
            size_t value_len = 0;
            size_t entry_size;

            if (!hpack_get_int(data, length, &pos, prefix_bits, &index))
                return 0;
            if (index == 0) {
                if (!hpack_read_string(data, length, &pos, &name, &name_len))
                    return 0;
            } else {
                const char *source_name;
                size_t source_len;

                if (index <= 61) {
                    if (!hpack_static_name(index, &source_name, &source_len, NULL, NULL))
                        return 0;
                } else {
                    uint32_t dynamic = index - 62;
                    if (dynamic >= decoder->count)
                        return 0;
                    source_name = decoder->entries[dynamic].name;
                    source_len = decoder->entries[dynamic].name_len;
                }
                name = (char *)malloc(source_len + 1);
                if (name == NULL)
                    return 0;
                memcpy(name, source_name, source_len);
                name[source_len] = 0;
                name_len = source_len;
            }
            if (!hpack_read_string(data, length, &pos, &value, &value_len)) {
                free(name);
                return 0;
            }
            if (callback != NULL && callback(context, name, name_len, value, value_len) == 0) {
                free(name);
                free(value);
                return 0;
            }
            if (!incremental) {
                free(name);
                free(value);
                decoded_any = 1;
                continue;
            }
            entry_size = name_len + value_len + 32;
            if (entry_size > decoder->max_size) {
                hpack_evict_all(decoder);
                free(name);
                free(value);
                return 0;
            }
            while (decoder->count != 0 && decoder->table_size + entry_size > decoder->max_size)
                hpack_evict_one(decoder);
            if (decoder->count == decoder->capacity) {
                uint32_t new_capacity = decoder->capacity == 0 ? 16 : decoder->capacity * 2;
                OGCoreHPACKEntry *entries = (OGCoreHPACKEntry *)realloc(decoder->entries, sizeof(*entries) * new_capacity);

                if (entries == NULL) {
                    free(name);
                    free(value);
                    return 0;
                }
                decoder->entries = entries;
                decoder->capacity = new_capacity;
            }
            memmove(&decoder->entries[1], &decoder->entries[0], sizeof(*decoder->entries) * decoder->count);
            decoder->entries[0].name = name;
            decoder->entries[0].name_len = name_len;
            decoder->entries[0].value = value;
            decoder->entries[0].value_len = value_len;
            ++decoder->count;
            decoder->table_size += (uint32_t)entry_size;
            decoded_any = 1;
        }
    }
    return 1;
}
