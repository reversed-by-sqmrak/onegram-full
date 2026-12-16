#ifndef OGCORE_H2_H
#define OGCORE_H2_H

#include <stddef.h>
#include <stdint.h>

typedef struct OGCoreH2 OGCoreH2;

typedef struct OGCoreH2Callbacks {
    void *context;
    int (*read)(void *context, void *buffer, size_t capacity);
    int (*write)(void *context, const void *buffer, size_t length);
    int (*pending)(void *context);
    int (*descriptor)(void *context);
    void (*close)(void *context);
} OGCoreH2Callbacks;

typedef void (*OGCoreH2Observer)(void *context, uint32_t stream_id, int event);

OGCoreH2 *OGCoreH2Create(const OGCoreH2Callbacks *callbacks, int close_on_destroy);
OGCoreH2 *OGCoreH2CreateWithWindow(const OGCoreH2Callbacks *callbacks, int close_on_destroy, int window);
void OGCoreH2Destroy(OGCoreH2 *h2);
int OGCoreH2Pump(OGCoreH2 *h2);
int OGCoreH2Feed(OGCoreH2 *h2, const void *data, size_t length);
int OGCoreH2Request(OGCoreH2 *h2, const char *const *headers, uint32_t header_count, int end_stream, int auto_close);
int OGCoreH2Send(OGCoreH2 *h2, uint32_t stream_id, const void *data, size_t length, int end_stream);
int OGCoreH2Receive(OGCoreH2 *h2, uint32_t stream_id, void *output, size_t capacity);
void OGCoreH2Close(OGCoreH2 *h2, uint32_t stream_id);
int OGCoreH2SendPing(OGCoreH2 *h2);
int64_t OGCoreH2SendWindow(OGCoreH2 *h2, uint32_t stream_id);
int OGCoreH2Status(OGCoreH2 *h2, uint32_t stream_id);
int OGCoreH2GRPCStatus(OGCoreH2 *h2, uint32_t stream_id);
int OGCoreH2Buffered(OGCoreH2 *h2, uint32_t stream_id);
int OGCoreH2Pending(OGCoreH2 *h2);
int OGCoreH2Descriptor(OGCoreH2 *h2);
int OGCoreH2Failed(OGCoreH2 *h2);
int OGCoreH2CanOpen(OGCoreH2 *h2);
int64_t OGCoreH2IdleMillis(OGCoreH2 *h2);
int64_t OGCoreH2PingAgeMillis(OGCoreH2 *h2);
void OGCoreH2Observe(OGCoreH2 *h2, OGCoreH2Observer observer, void *context);

#endif
