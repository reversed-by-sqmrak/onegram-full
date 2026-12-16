#include "OGCoreH2.h"

#include "OGCoreHPACK.h"

#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <sys/sysctl.h>
#include <sys/time.h>

typedef struct OGCoreH2Stream {
    uint32_t id;
    int64_t send_window;
    uint8_t *data;
    uint32_t data_start;
    uint32_t data_end;
    uint32_t data_capacity;
    uint32_t recv_unacked;
    int status;
    int grpc_status;
    int local_closed;
    int remote_closed;
    int reset;
    int auto_close;
} OGCoreH2Stream;

struct OGCoreH2 {
    void *context;
    int (*read_cb)(void *context, void *buffer, size_t capacity);
    int (*write_cb)(void *context, const void *buffer, size_t length);
    int (*pending_cb)(void *context);
    int (*descriptor_cb)(void *context);
    void (*close_cb)(void *context);
    int close_on_destroy;
    OGCoreHPACKDecoder *hpack;
    OGCoreH2Stream **streams;
    uint32_t stream_count;
    uint32_t stream_capacity;
    uint32_t next_stream_id;
    int64_t connection_send_window;
    int64_t initial_stream_window;
    uint32_t max_frame_size;
    uint32_t max_concurrent;
    uint32_t connection_recv_unacked;
    uint8_t *recv_buffer;
    uint32_t recv_start;
    uint32_t recv_end;
    uint32_t recv_capacity;
    uint8_t *header_buffer;
    uint32_t header_len;
    uint32_t header_stream;
    int header_end_stream;
    int failed;
    int goaway_received;
    uint32_t goaway_last_stream;
    uint32_t stream_window;
    uint32_t connection_window;
    int64_t last_activity_ms;
    int64_t ping_sent_ms;
    uint8_t ping_payload[8];
    int ping_outstanding;
    OGCoreH2Observer observer_cb;
    void *observer_context;
};

static int64_t h2_now_ms(void)
{
    struct timeval tv;

    gettimeofday(&tv, NULL);
    return (int64_t)tv.tv_sec * 1000 + tv.tv_usec / 1000;
}

static uint32_t h2_memory_target(void)
{
    uint64_t memory = 0;
    size_t size = sizeof(memory);

    if (sysctlbyname("hw.memsize", &memory, &size, NULL, 0) != 0 || size != sizeof(memory))
        memory = 0;
    if (memory == 0 || (memory >> 6) == 0)
        return 0x1000000u;
    if (memory > 0x4000003FULL)
        return 0x1000000u;
    if (memory < 0x8000000ULL)
        return 0x200000u;
    return (uint32_t)(memory >> 6);
}

static uint32_t h2_read_u32_be(const uint8_t *data)
{
    return ((uint32_t)data[0] << 24) | ((uint32_t)data[1] << 16) | ((uint32_t)data[2] << 8) | data[3];
}

static void h2_write_u32_be(uint8_t *data, uint32_t value)
{
    data[0] = (uint8_t)((value >> 24) & 0x7F);
    data[1] = (uint8_t)(value >> 16);
    data[2] = (uint8_t)(value >> 8);
    data[3] = (uint8_t)value;
}

static OGCoreH2Stream *h2_find_stream(OGCoreH2 *h2, uint32_t stream_id)
{
    for (uint32_t i = 0; i < h2->stream_count; ++i) {
        if (h2->streams[i]->id == stream_id)
            return h2->streams[i];
    }
    return NULL;
}

static void h2_remove_stream(OGCoreH2 *h2, OGCoreH2Stream *stream)
{
    for (uint32_t i = 0; i < h2->stream_count; ++i) {
        if (h2->streams[i] == stream) {
            memmove(&h2->streams[i], &h2->streams[i + 1], sizeof(*h2->streams) * (h2->stream_count - i - 1));
            --h2->stream_count;
            break;
        }
    }
    free(stream->data);
    free(stream);
}

static int h2_send_frame(OGCoreH2 *h2, uint8_t type, uint8_t flags, uint32_t stream_id, const void *payload, size_t length)
{
    uint8_t local[73];
    uint8_t *frame = local;
    int ok = 0;

    if (length > 64) {
        frame = (uint8_t *)malloc(length + 9);
        if (frame == NULL)
            return 0;
    }
    frame[0] = (uint8_t)(length >> 16);
    frame[1] = (uint8_t)(length >> 8);
    frame[2] = (uint8_t)length;
    frame[3] = type;
    frame[4] = flags;
    frame[5] = (uint8_t)((stream_id >> 24) & 0x7F);
    frame[6] = (uint8_t)(stream_id >> 16);
    frame[7] = (uint8_t)(stream_id >> 8);
    frame[8] = (uint8_t)stream_id;
    if (length != 0)
        memcpy(frame + 9, payload, length);
    if (!h2->failed) {
        ok = 1;
        if (h2->write_cb(h2->context, frame, length + 9) == 0) {
            h2->failed = 1;
            ok = 0;
        }
    }
    if (frame != local)
        free(frame);
    return ok;
}

static int h2_add_connection_window(OGCoreH2 *h2, uint32_t amount)
{
    uint8_t payload[4];
    uint32_t limit;

    h2->connection_recv_unacked += amount;
    limit = h2->connection_window < 0x1000000u ? h2->connection_window >> 2 : 0x400000u;
    if (h2->connection_recv_unacked >= limit) {
        h2_write_u32_be(payload, h2->connection_recv_unacked);
        if (!h2_send_frame(h2, 8, 0, 0, payload, 4))
            return 0;
        h2->connection_recv_unacked = 0;
    }
    return 1;
}

static int h2_add_stream_window(OGCoreH2 *h2, OGCoreH2Stream *stream, uint32_t amount)
{
    uint8_t payload[4];
    uint32_t limit;

    stream->recv_unacked += amount;
    limit = h2->stream_window < 0x400000u ? h2->stream_window >> 2 : 0x100000u;
    if (stream->recv_unacked >= limit) {
        h2_write_u32_be(payload, stream->recv_unacked);
        if (!h2_send_frame(h2, 8, 0, stream->id, payload, 4))
            return 0;
        stream->recv_unacked = 0;
    }
    return 1;
}

static int h2_header_callback(void *context, const char *name, size_t name_len, const char *value, size_t value_len)
{
    OGCoreH2Stream *stream = (OGCoreH2Stream *)context;
    char buffer[16];

    if (stream == NULL || value_len > 15)
        return 1;
    memcpy(buffer, value, value_len);
    buffer[value_len] = 0;
    if (name_len == 11 && memcmp(name, "grpc-status", 11) == 0)
        stream->grpc_status = atoi(buffer);
    else if (name_len == 7 && memcmp(name, ":status", 7) == 0)
        stream->status = atoi(buffer);
    return 1;
}

static int h2_process_headers(OGCoreH2 *h2)
{
    OGCoreH2Stream *stream = h2_find_stream(h2, h2->header_stream);

    if (!OGCoreHPACKDecode(h2->hpack, h2->header_buffer, h2->header_len, h2_header_callback, stream))
        return 0;
    h2->header_len = 0;
    h2->header_stream = 0;
    if (stream == NULL)
        return 1;
    if (h2->header_end_stream != 0)
        stream->remote_closed = 1;
    if (stream->auto_close != 0) {
        if (stream->status != 0 && stream->status != 200) {
            uint8_t payload[4];

            if (h2->observer_cb == NULL) {
                h2->failed = 1;
                return 1;
            }
            if (!stream->reset) {
                h2_write_u32_be(payload, 0x8000000u);
                (void)h2_send_frame(h2, 3, 0, stream->id, payload, 4);
            }
            {
                uint32_t id = stream->id;
                h2_remove_stream(h2, stream);
                h2->observer_cb(h2->observer_context, id, 2);
            }
            return 1;
        }
        if (!stream->reset && !(stream->local_closed && stream->remote_closed))
            return 1;
        {
            uint32_t id = stream->id;
            h2_remove_stream(h2, stream);
            if (h2->observer_cb != NULL)
                h2->observer_cb(h2->observer_context, id, 1);
        }
        return 1;
    }
    if (h2->observer_cb != NULL)
        h2->observer_cb(h2->observer_context, stream->id, 0);
    return 1;
}

static int h2_parse(OGCoreH2 *h2)
{
    for (;;) {
        uint8_t *frame;
        uint32_t available;
        uint32_t frame_len;
        uint8_t type;
        uint8_t flags;
        uint32_t stream_id;
        uint8_t *payload;
        uint32_t expected_stream;

        if (h2->failed)
            return 0;
        available = h2->recv_end - h2->recv_start;
        if (available < 9)
            break;
        frame = h2->recv_buffer + h2->recv_start;
        frame_len = ((uint32_t)frame[0] << 16) | ((uint32_t)frame[1] << 8) | frame[2];
        if (frame_len > 0x4000u)
            return 0;
        if (available < frame_len + 9)
            break;
        h2->recv_start += frame_len + 9;
        type = frame[3];
        flags = frame[4];
        stream_id = ((uint32_t)frame[5] << 24) & 0x7F000000u;
        stream_id |= ((uint32_t)frame[6] << 16) | ((uint32_t)frame[7] << 8) | frame[8];
        payload = frame + 9;
        expected_stream = h2->header_stream;
        if (expected_stream != 0 && type != 9)
            return 0;

        switch (type) {
        case 0: {
            OGCoreH2Stream *stream;
            uint32_t padding = 0;
            uint32_t offset = 0;

            if (stream_id == 0)
                return 0;
            if (flags & 8) {
                if (frame_len == 0)
                    return 0;
                padding = payload[0];
                offset = 1;
            }
            if (padding + offset > frame_len)
                return 0;
            stream = h2_find_stream(h2, stream_id);
            if (stream != NULL && !stream->reset && !stream->auto_close) {
                uint32_t after_offset = frame_len - offset;
                uint32_t data_len = after_offset - padding;

                if (data_len != 0) {
                    uint32_t start = stream->data_start;
                    uint32_t end = stream->data_end;
                    uint32_t capacity = stream->data_capacity;
                    uint32_t destination;

                    if (start == end) {
                        start = 0;
                        end = 0;
                    }
                    if (capacity - end >= data_len) {
                        destination = end;
                    } else {
                        uint32_t used = end - start;

                        if (start != 0 && capacity - used >= data_len) {
                            memmove(stream->data, stream->data + start, used);
                            start = 0;
                            end = used;
                            destination = used;
                        } else {
                            uint32_t old_capacity;
                            uint32_t new_capacity;
                            uint8_t *buffer;

                            if (capacity == 0)
                                new_capacity = 0x8000u;
                            else
                                new_capacity = capacity;
                            do {
                                old_capacity = new_capacity;
                                new_capacity *= 2;
                            } while (old_capacity - used < data_len);
                            if (old_capacity > 2 * h2->stream_window + 0x10000u)
                                return 0;
                            buffer = (uint8_t *)malloc(old_capacity);
                            if (buffer == NULL)
                                return 0;
                            if (start != end)
                                memcpy(buffer, stream->data + start, used);
                            free(stream->data);
                            stream->data = buffer;
                            stream->data_capacity = old_capacity;
                            start = 0;
                            end = used;
                            destination = used;
                        }
                    }
                    memcpy(stream->data + destination, payload + offset, data_len);
                    stream->data_start = start;
                    stream->data_end = destination + data_len;
                }
                if (!h2_add_connection_window(h2, offset + padding))
                    return 0;
                if (!stream->remote_closed && !stream->reset) {
                    if (!h2_add_stream_window(h2, stream, offset + padding))
                        return 0;
                }
            } else {
                if (!h2_add_connection_window(h2, frame_len))
                    return 0;
                if (stream == NULL)
                    continue;
            }
            if (flags & 1)
                stream->remote_closed = 1;
            if (stream->auto_close != 0) {
                if (stream->reset || (stream->local_closed && stream->remote_closed)) {
                    uint32_t id = stream->id;

                    h2_remove_stream(h2, stream);
                    if (h2->observer_cb != NULL)
                        h2->observer_cb(h2->observer_context, id, 1);
                }
            } else if (h2->observer_cb != NULL) {
                h2->observer_cb(h2->observer_context, stream->id, 0);
            }
            continue;
        }
        case 1: {
            uint32_t padding = 0;
            uint32_t offset = 0;
            uint32_t data_len;
            uint8_t *buffer;

            if (stream_id == 0)
                return 0;
            if (flags & 8) {
                if (frame_len == 0)
                    return 0;
                padding = payload[0];
                offset = 1;
            }
            if (flags & 0x20)
                offset += 5;
            if (offset + padding > frame_len)
                return 0;
            h2->header_len = 0;
            h2->header_stream = stream_id;
            h2->header_end_stream = (flags & 1) ? 1 : 0;
            data_len = frame_len - offset - padding;
            if (data_len > 0x40000u)
                return 0;
            buffer = (uint8_t *)realloc(h2->header_buffer, data_len + 1);
            if (buffer == NULL)
                return 0;
            h2->header_buffer = buffer;
            if (data_len != 0)
                memcpy(buffer, payload + offset, data_len);
            h2->header_len = data_len;
            if (flags & 4) {
                if (!h2_process_headers(h2))
                    return 0;
            }
            continue;
        }
        case 2:
            continue;
        case 3: {
            OGCoreH2Stream *stream;

            if (stream_id == 0 || frame_len != 4)
                return 0;
            stream = h2_find_stream(h2, stream_id);
            if (stream == NULL)
                continue;
            stream->reset = 1;
            if (stream->auto_close != 0) {
                if (h2->observer_cb == NULL) {
                    h2->failed = 1;
                    h2_remove_stream(h2, stream);
                } else {
                    uint32_t id = stream->id;

                    h2_remove_stream(h2, stream);
                    h2->observer_cb(h2->observer_context, id, 2);
                }
            } else if (h2->observer_cb != NULL) {
                h2->observer_cb(h2->observer_context, stream->id, 0);
            }
            continue;
        }
        case 4: {
            uint32_t i;

            if (stream_id != 0)
                return 0;
            if (flags & 1) {
                if (frame_len != 0)
                    return 0;
                continue;
            }
            if (frame_len % 6 != 0)
                return 0;
            for (i = 0; i < frame_len; i += 6) {
                uint32_t setting = ((uint32_t)payload[i] << 8) | payload[i + 1];
                uint32_t value = h2_read_u32_be(payload + i + 2);

                switch (setting) {
                case 3:
                    h2->max_concurrent = value;
                    break;
                case 5:
                    if (value < 0x4000u || value > 0xFFFFFFu)
                        return 0;
                    h2->max_frame_size = value;
                    break;
                case 4: {
                    int64_t delta;

                    if ((int32_t)value < 0)
                        return 0;
                    delta = (int64_t)value - h2->initial_stream_window;
                    for (uint32_t j = 0; j < h2->stream_count; ++j)
                        h2->streams[j]->send_window += delta;
                    h2->initial_stream_window = value;
                    break;
                }
                default:
                    break;
                }
            }
            if (!h2_send_frame(h2, 4, 1, 0, NULL, 0))
                return 0;
            continue;
        }
        case 5:
            return 0;
        case 6:
            if (stream_id != 0 || frame_len != 8)
                return 0;
            if (flags & 1) {
                if (h2->ping_outstanding && memcmp(payload, h2->ping_payload, 8) == 0)
                    h2->ping_outstanding = 0;
            } else {
                if (!h2_send_frame(h2, 6, 1, 0, payload, 8))
                    return 0;
            }
            continue;
        case 7: {
            uint32_t last_stream;
            uint32_t i;

            if (stream_id != 0 || frame_len < 8)
                return 0;
            h2->goaway_received = 1;
            last_stream = h2_read_u32_be(payload) & 0x7FFFFFFFu;
            h2->goaway_last_stream = last_stream;
            i = h2->stream_count;
            while (i > 0) {
                OGCoreH2Stream *stream = h2->streams[--i];

                if (stream->id <= last_stream)
                    continue;
                stream->reset = 1;
                if (stream->auto_close == 0) {
                    if (h2->observer_cb != NULL)
                        h2->observer_cb(h2->observer_context, stream->id, 0);
                    continue;
                }
                if (h2->observer_cb == NULL)
                    continue;
                {
                    uint32_t id = stream->id;

                    h2_remove_stream(h2, stream);
                    h2->observer_cb(h2->observer_context, id, 2);
                }
            }
            continue;
        }
        case 8: {
            uint32_t increment;

            if (frame_len != 4)
                return 0;
            increment = h2_read_u32_be(payload) & 0x7FFFFFFFu;
            if (increment == 0) {
                if (stream_id != 0)
                    return 0;
                continue;
            }
            if (stream_id != 0) {
                OGCoreH2Stream *stream = h2_find_stream(h2, stream_id);

                if (stream != NULL)
                    stream->send_window += increment;
            } else {
                h2->connection_send_window += increment;
            }
            continue;
        }
        case 9: {
            uint32_t new_len;
            uint8_t *buffer;

            if (expected_stream == 0 || expected_stream != stream_id)
                return 0;
            new_len = h2->header_len + frame_len;
            if (new_len > 0x40000u)
                return 0;
            buffer = (uint8_t *)realloc(h2->header_buffer, new_len + 1);
            if (buffer == NULL)
                return 0;
            h2->header_buffer = buffer;
            if (frame_len != 0)
                memcpy(buffer + h2->header_len, payload, frame_len);
            h2->header_len = new_len;
            if (flags & 4) {
                if (!h2_process_headers(h2))
                    return 0;
            }
            continue;
        }
        default:
            continue;
        }
    }
    if (h2->failed)
        return 0;
    if (h2->recv_start == h2->recv_end) {
        h2->recv_start = 0;
        h2->recv_end = 0;
        return 1;
    }
    if (h2->recv_start != 0) {
        uint32_t remaining = h2->recv_end - h2->recv_start;

        memmove(h2->recv_buffer, h2->recv_buffer + h2->recv_start, remaining);
        h2->recv_start = 0;
        h2->recv_end = remaining;
    }
    return 1;
}

OGCoreH2 *OGCoreH2Create(const OGCoreH2Callbacks *callbacks, int close_on_destroy)
{
    return OGCoreH2CreateWithWindow(callbacks, close_on_destroy, 0);
}

OGCoreH2 *OGCoreH2CreateWithWindow(const OGCoreH2Callbacks *callbacks, int close_on_destroy, int window)
{
    OGCoreH2 *h2;
    uint32_t connection_window;
    uint8_t settings[12] = {0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00, 0x00};

    if (callbacks == NULL)
        return NULL;
    h2 = (OGCoreH2 *)calloc(1, sizeof(*h2));
    if (h2 == NULL)
        return NULL;
    connection_window = h2_memory_target();
    h2->connection_window = connection_window;
    if (window <= 65534)
        window = (int)(connection_window <= 0x01000003u ? connection_window >> 2 : 0x400000u);
    if ((uint32_t)window > connection_window)
        window = (int)connection_window;
    h2->stream_window = (uint32_t)window;
    h2->last_activity_ms = h2_now_ms();
    h2->context = callbacks->context;
    h2->read_cb = callbacks->read;
    h2->write_cb = callbacks->write;
    h2->pending_cb = callbacks->pending;
    h2->descriptor_cb = callbacks->descriptor;
    h2->close_cb = callbacks->close;
    h2->close_on_destroy = close_on_destroy;
    h2->hpack = OGCoreHPACKDecoderCreate(4096);
    h2->next_stream_id = 1;
    h2->connection_send_window = 65535;
    h2->initial_stream_window = 65535;
    h2->max_frame_size = 0x4000;
    h2->max_concurrent = 100;
    h2->recv_capacity = 32777;
    h2->recv_buffer = (uint8_t *)malloc(h2->recv_capacity);
    settings[8] = (uint8_t)(window >> 24);
    settings[9] = (uint8_t)(window >> 16);
    settings[10] = (uint8_t)(window >> 8);
    settings[11] = (uint8_t)window;
    if (h2->hpack == NULL || h2->recv_buffer == NULL)
        goto fail;
    if (h2->write_cb(h2->context, "PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n", 24) == 0)
        goto fail;
    if (!h2_send_frame(h2, 4, 0, 0, settings, 12))
        goto fail;
    {
        uint8_t update[4];
        uint32_t increment = connection_window - 0xFFFFu;

        h2_write_u32_be(update, increment);
        if (!h2_send_frame(h2, 8, 0, 0, update, 4))
            goto fail;
    }
    return h2;

fail:
    h2->close_on_destroy = 0;
    OGCoreH2Destroy(h2);
    return NULL;
}

void OGCoreH2Destroy(OGCoreH2 *h2)
{
    if (h2 == NULL)
        return;
    for (uint32_t i = 0; i < h2->stream_count; ++i) {
        OGCoreH2Stream *stream = h2->streams[i];

        if (stream != NULL) {
            free(stream->data);
            free(stream);
        }
    }
    free(h2->streams);
    free(h2->recv_buffer);
    free(h2->header_buffer);
    OGCoreHPACKDecoderDestroy(h2->hpack);
    if (h2->close_on_destroy != 0 && h2->close_cb != NULL)
        h2->close_cb(h2->context);
    free(h2);
}

int OGCoreH2Pump(OGCoreH2 *h2)
{
    int result = -1;
    int received;

    if (h2 == NULL)
        return -1;
    if (h2->failed != 0)
        return -1;
    received = h2->read_cb(h2->context, h2->recv_buffer + h2->recv_end, h2->recv_capacity - h2->recv_end);
    result = -2;
    if (received == -2)
        return result;
    if (received != 0) {
        if (received < 0) {
            h2->failed = 1;
            return -1;
        }
        h2->recv_end += (uint32_t)received;
        h2->last_activity_ms = h2_now_ms();
        if (!h2_parse(h2)) {
            h2->failed = 1;
            return -1;
        }
        result = 1;
    } else {
        h2->failed = 1;
        result = 0;
    }
    return result;
}

int OGCoreH2Feed(OGCoreH2 *h2, const void *data, size_t length)
{
    const uint8_t *input = (const uint8_t *)data;

    if (h2 == NULL)
        return 0;
    if (h2->failed != 0)
        return 0;
    h2->last_activity_ms = h2_now_ms();
    for (;;) {
        uint32_t available;
        size_t chunk;

        if (length == 0)
            return 1;
        available = h2->recv_capacity - h2->recv_end;
        chunk = length < available ? length : available;
        if (chunk != 0) {
            memcpy(h2->recv_buffer + h2->recv_end, input, chunk);
            input += chunk;
            length -= chunk;
            h2->recv_end += (uint32_t)chunk;
            if (h2_parse(h2))
                continue;
        }
        h2->failed = 1;
        return 0;
    }
}

int OGCoreH2Request(OGCoreH2 *h2, const char *const *headers, uint32_t header_count, int end_stream, int auto_close)
{
    size_t buffer_size;
    size_t encoded_len = 0;
    uint8_t *buffer;
    int stream_id;
    OGCoreH2Stream *stream;

    if (h2 == NULL || h2->failed != 0 || h2->goaway_received != 0 || (int32_t)h2->next_stream_id < 1)
        return -1;
    for (;;) {
        uint32_t active = 0;

        for (uint32_t i = 0; i < h2->stream_count; ++i) {
            OGCoreH2Stream *candidate = h2->streams[i];

            if (candidate->reset == 0 && !(candidate->local_closed && candidate->remote_closed))
                ++active;
        }
        if (active < h2->max_concurrent)
            break;
        if (h2->failed != 0)
            return -1;
        {
            int received = h2->read_cb(h2->context, h2->recv_buffer + h2->recv_end, h2->recv_capacity - h2->recv_end);

            if (received != -2) {
                if (received <= 0) {
                    h2->failed = 1;
                    return -1;
                }
                h2->recv_end += (uint32_t)received;
                h2->last_activity_ms = h2_now_ms();
                if (!h2_parse(h2)) {
                    h2->failed = 1;
                    return -1;
                }
            }
        }
    }
    buffer_size = 64;
    for (uint32_t i = 0; i < header_count; ++i) {
        buffer_size += strlen(headers[i * 2]) + strlen(headers[i * 2 + 1]) + 16;
    }
    buffer = (uint8_t *)malloc(buffer_size);
    if (buffer == NULL)
        return -1;
    for (uint32_t i = 0; i < header_count; ++i) {
        int encoded = OGCoreHPACKEncodeField(buffer + encoded_len, buffer_size - encoded_len,
                                             headers[i * 2], strlen(headers[i * 2]),
                                             headers[i * 2 + 1], strlen(headers[i * 2 + 1]));

        if (encoded == 0) {
            free(buffer);
            return -1;
        }
        encoded_len += (size_t)encoded;
    }
    if (h2->stream_count == h2->stream_capacity) {
        uint32_t new_capacity = h2->stream_count == 0 ? 8 : h2->stream_count * 2;
        OGCoreH2Stream **streams = (OGCoreH2Stream **)realloc(h2->streams, sizeof(*streams) * new_capacity);

        if (streams == NULL) {
            free(buffer);
            return -1;
        }
        h2->streams = streams;
        h2->stream_capacity = new_capacity;
    }
    stream = (OGCoreH2Stream *)calloc(1, sizeof(*stream));
    if (stream == NULL) {
        free(buffer);
        return -1;
    }
    stream_id = (int)h2->next_stream_id;
    h2->next_stream_id += 2;
    stream->id = (uint32_t)stream_id;
    stream->send_window = h2->initial_stream_window;
    stream->auto_close = auto_close;
    stream->grpc_status = -1;
    stream->local_closed = end_stream;
    h2->streams[h2->stream_count++] = stream;
    {
        size_t offset = 0;

        for (;;) {
            size_t chunk = encoded_len - offset;
            uint8_t flags = 0;
            uint8_t type;

            if (chunk > h2->max_frame_size)
                chunk = h2->max_frame_size;
            if (end_stream != 0 && offset == 0)
                flags |= 1;
            if (offset + chunk >= encoded_len)
                flags |= 4;
            type = offset == 0 ? 1 : 9;
            if (!h2_send_frame(h2, type, flags, (uint32_t)stream_id, buffer + offset, chunk)) {
                free(buffer);
                return -1;
            }
            offset += chunk;
            if (offset >= encoded_len) {
                free(buffer);
                return stream_id;
            }
        }
    }
}

int OGCoreH2Send(OGCoreH2 *h2, uint32_t stream_id, const void *data, size_t length, int end_stream)
{
    const uint8_t *input = (const uint8_t *)data;
    OGCoreH2Stream *stream;
    size_t sent = 0;
    int result = 0;

    if (h2 == NULL)
        return 0;
    stream = h2_find_stream(h2, stream_id);
    if (stream == NULL || stream->local_closed != 0 || stream->reset != 0 || h2->failed != 0)
        return 0;
    for (;;) {
        int64_t window;
        size_t chunk;

        if (sent >= length) {
            result = 1;
            if (!end_stream || stream->local_closed != 0)
                return result;
        }
        window = h2->connection_send_window;
        if (stream->send_window < window)
            window = stream->send_window;
        chunk = length - sent;
        if (chunk > h2->max_frame_size)
            chunk = h2->max_frame_size;
        if (sent != length && window <= 0) {
            int received;

            if (h2->failed != 0)
                return 0;
            for (;;) {
                received = h2->read_cb(h2->context, h2->recv_buffer + h2->recv_end, h2->recv_capacity - h2->recv_end);
                if (received != -2)
                    break;
            }
            if (received <= 0) {
                h2->failed = 1;
                return 0;
            }
            h2->recv_end += (uint32_t)received;
            h2->last_activity_ms = h2_now_ms();
            if (!h2_parse(h2)) {
                h2->failed = 1;
                return 0;
            }
            {
                uint32_t i;

                result = 0;
                for (i = 0; i < h2->stream_count; ++i) {
                    stream = h2->streams[i];
                    if (stream->id == stream_id)
                        break;
                }
                if (i >= h2->stream_count || stream->reset != 0)
                    return 0;
            }
            continue;
        }
        if (sent != length && window < (int64_t)chunk)
            chunk = (size_t)window;
        result = 0;
        if (!h2_send_frame(h2, 0, (uint8_t)(end_stream && sent + chunk == length), stream_id, input + sent, chunk))
            return result;
        sent += chunk;
        stream->send_window -= (int64_t)chunk;
        h2->connection_send_window -= (int64_t)chunk;
        if (sent == length) {
            uint32_t id;

            if (!end_stream)
                return 1;
            stream->local_closed = 1;
            id = stream->id;
            if (stream->auto_close != 0) {
                if (stream->reset || stream->remote_closed) {
                    h2_remove_stream(h2, stream);
                    if (h2->observer_cb != NULL)
                        h2->observer_cb(h2->observer_context, id, 1);
                }
            } else if (h2->observer_cb != NULL) {
                h2->observer_cb(h2->observer_context, id, 0);
            }
            return 1;
        }
    }
}

int OGCoreH2Receive(OGCoreH2 *h2, uint32_t stream_id, void *output, size_t capacity)
{
    OGCoreH2Stream *stream;
    uint32_t available;
    size_t count;

    if (h2 == NULL)
        return -1;
    stream = h2_find_stream(h2, stream_id);
    if (stream == NULL)
        return -1;
    available = stream->data_end - stream->data_start;
    if (available == 0) {
        if (stream->reset != 0)
            return -1;
        if (stream->remote_closed != 0)
            return 0;
        if (h2->failed != 0)
            return -1;
        return -2;
    }
    count = available < capacity ? available : capacity;
    if (count != 0) {
        memcpy(output, stream->data + stream->data_start, count);
        stream->data_start += (uint32_t)count;
    }
    if (!h2_add_connection_window(h2, (uint32_t)count))
        return -1;
    if (stream->remote_closed != 0)
        return (int)count;
    if (stream->reset != 0)
        return (int)count;
    if (!h2_add_stream_window(h2, stream, (uint32_t)count))
        return -1;
    return (int)count;
}

void OGCoreH2Close(OGCoreH2 *h2, uint32_t stream_id)
{
    OGCoreH2Stream *stream;

    if (h2 == NULL)
        return;
    stream = h2_find_stream(h2, stream_id);
    if (stream == NULL)
        return;
    if (stream->reset == 0 && (stream->local_closed == 0 || stream->remote_closed == 0)) {
        uint8_t payload[4];

        h2_write_u32_be(payload, 0x8000000u);
        (void)h2_send_frame(h2, 3, 0, stream_id, payload, 4);
    }
    h2_remove_stream(h2, stream);
}

int OGCoreH2SendPing(OGCoreH2 *h2)
{
    uint8_t payload[8];

    if (h2 == NULL || h2->failed != 0)
        return 0;
    if (h2->ping_outstanding != 0)
        return 1;
    for (uint32_t i = 0; i < 8; ++i)
        h2->ping_payload[i] = (uint8_t)arc4random();
    memcpy(payload, h2->ping_payload, 8);
    if (!h2_send_frame(h2, 6, 0, 0, payload, 8))
        return 0;
    h2->ping_outstanding = 1;
    h2->ping_sent_ms = h2_now_ms();
    return 1;
}

int64_t OGCoreH2SendWindow(OGCoreH2 *h2, uint32_t stream_id)
{
    OGCoreH2Stream *stream;

    if (h2 == NULL)
        return -1;
    stream = h2_find_stream(h2, stream_id);
    if (stream == NULL || stream->reset != 0 || stream->local_closed != 0 || h2->failed != 0)
        return -1;
    if (stream->send_window < h2->connection_send_window)
        return stream->send_window;
    return h2->connection_send_window;
}

int OGCoreH2Status(OGCoreH2 *h2, uint32_t stream_id)
{
    OGCoreH2Stream *stream;

    if (h2 == NULL)
        return 0;
    stream = h2_find_stream(h2, stream_id);
    return stream == NULL ? 0 : stream->status;
}

int OGCoreH2GRPCStatus(OGCoreH2 *h2, uint32_t stream_id)
{
    OGCoreH2Stream *stream;

    if (h2 == NULL)
        return -1;
    stream = h2_find_stream(h2, stream_id);
    return stream == NULL ? -1 : stream->grpc_status;
}

int OGCoreH2Buffered(OGCoreH2 *h2, uint32_t stream_id)
{
    OGCoreH2Stream *stream;

    if (h2 == NULL)
        return 0;
    stream = h2_find_stream(h2, stream_id);
    if (stream == NULL)
        return 0;
    if (stream->data_end > stream->data_start)
        return 1;
    if (stream->remote_closed != 0)
        return 1;
    return stream->reset != 0;
}

int OGCoreH2Pending(OGCoreH2 *h2)
{
    if (h2 == NULL || h2->pending_cb == NULL)
        return 0;
    return h2->pending_cb(h2->context) != 0;
}

int OGCoreH2Descriptor(OGCoreH2 *h2)
{
    if (h2 == NULL || h2->descriptor_cb == NULL)
        return -1;
    return h2->descriptor_cb(h2->context);
}

int OGCoreH2Failed(OGCoreH2 *h2)
{
    return h2 == NULL ? 1 : h2->failed;
}

int OGCoreH2CanOpen(OGCoreH2 *h2)
{
    uint32_t active = 0;

    if (h2 == NULL || h2->failed != 0 || h2->goaway_received != 0 || (int32_t)h2->next_stream_id < 1)
        return 0;
    for (uint32_t i = 0; i < h2->stream_count; ++i) {
        OGCoreH2Stream *stream = h2->streams[i];

        if (stream->reset == 0 && !(stream->local_closed && stream->remote_closed))
            ++active;
    }
    return active < h2->max_concurrent ? 1 : 0;
}

int64_t OGCoreH2IdleMillis(OGCoreH2 *h2)
{
    int64_t now;

    if (h2 == NULL)
        return 0;
    now = h2_now_ms();
    if (now <= h2->last_activity_ms)
        return 0;
    return now - h2->last_activity_ms;
}

int64_t OGCoreH2PingAgeMillis(OGCoreH2 *h2)
{
    int64_t now;

    if (h2 == NULL || h2->ping_outstanding == 0)
        return -1;
    now = h2_now_ms();
    if (now <= h2->ping_sent_ms)
        return 0;
    return now - h2->ping_sent_ms;
}

void OGCoreH2Observe(OGCoreH2 *h2, OGCoreH2Observer observer, void *context)
{
    if (h2 == NULL)
        return;
    h2->observer_cb = observer;
    h2->observer_context = context;
}
