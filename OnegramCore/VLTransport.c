#include "VLTransport.h"

#include <errno.h>
#include <poll.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

#include "VLRequest.h"
#include "VLXUDP.h"

typedef struct {
    uint8_t *data;
    size_t offset;
    size_t length;
    size_t capacity;
} VLReadBuffer;

struct VLTransport {
    VLTransportOptionsC upload;
    VLTransportOptionsC download;
    int splitFlag;

    OGCoreH2Callbacks callbacks;
    VLTransportSplitBuilder splitBuilder;
    void *splitContext;

    OGCoreH2 *h2;
    OGCoreH2 *h2Split;
    uint32_t streamId;
    uint32_t splitStreamId;

    uint8_t *grpcData;
    size_t grpcLength;
    size_t grpcCapacity;
    VLReadBuffer input;
    char sessionID[256];
    uint64_t sequence;
    int maxUploadChunk;

    uint8_t *output;
    size_t outputLength;
    size_t outputCapacity;
    int64_t lastSendAt;
    int sendInterval;

    VLHTTPResponseState httpState;

    OGCoreH2Callbacks splitCallbacks;
    int splitActive;
    VLHTTPResponseState splitHttpState;
    int splitRequestCount;
    int setupResult;
    int doneFlag;
    int failed;
    int useMux;
    VLMuxPool *uploadPool;
    VLMuxPool *downloadPool;
    VLMuxClient *uploadClient;
    VLMuxClient *downloadClient;
    VLMuxStream *muxStream;
    VLMuxStream *muxStreamSplit;
    VLTransportMuxBuilder muxBuilder;
    void *muxContext;
    int muxFailed;
};

static int vl_xhttp_post(VLTransport *transport, const void *data, size_t length);

static int64_t vl_transport_now_ms(void)
{
    struct timeval now;

    gettimeofday(&now, NULL);
    return (int64_t)now.tv_sec * 1000 + now.tv_usec / 1000;
}

static int vl_transport_random_between(int low, int high)
{
    if (high > low)
        low += (int)(arc4random() % (unsigned int)(high - low + 1));
    return low;
}

static void vl_transport_normalize_path(VLTransportOptionsC *options)
{
    char *path = options->path;
    size_t length;

    if (path[0] != '/') {
        length = strnlen(path, 0x3FEu);
        memmove(path + 1, path, length);
        path[0] = '/';
        path[length + 1] = '\0';
    }
    if (options->kind == 2 &&
        (options->sessionPlacement == 0 || options->sequencePlacement == 0)) {
        length = strlen(path);
        if ((length + 1) < 1024 && length != 0 && path[length - 1] != '/') {
            path[length] = '/';
            path[length + 1] = '\0';
        }
    }
}

static int vl_transport_append_input(VLTransport *transport, const void *bytes,
                                     size_t length)
{
    VLReadBuffer *buffer = &transport->input;
    size_t used;
    size_t capacity;
    uint8_t *data;

    if (length == 0)
        return 1;
    if (buffer->offset == buffer->length) {
        buffer->offset = 0;
        buffer->length = 0;
    }
    if (buffer->capacity - buffer->length >= length) {
        memcpy(buffer->data + buffer->length, bytes, length);
        buffer->length += length;
        return 1;
    }
    used = buffer->length - buffer->offset;
    capacity = buffer->capacity != 0 ? buffer->capacity : 0x8000u;
    while (capacity < used + length) {
        if (capacity > SIZE_MAX / 2)
            return 0;
        capacity *= 2;
    }
    data = (uint8_t *)malloc(capacity);
    if (data == NULL)
        return 0;
    if (used != 0)
        memcpy(data, buffer->data + buffer->offset, used);
    free(buffer->data);
    buffer->data = data;
    buffer->capacity = capacity;
    buffer->offset = 0;
    buffer->length = used;
    memcpy(buffer->data + buffer->length, bytes, length);
    buffer->length += length;
    return 1;
}

static int vl_transport_h2_headers(const VLRequest *request, const char *scheme,
                                   const char *authority, const char *contentLength,
                                   const char **headers, int capacity)
{
    int count = 0;
    int i;

#define VL_ADD_HEADER(name, value)                                             \
    do {                                                                       \
        if (count + 2 > capacity)                                              \
            return -1;                                                         \
        headers[count++] = (name);                                             \
        headers[count++] = (value);                                            \
    } while (0)

    VL_ADD_HEADER(":method", request->method);
    VL_ADD_HEADER(":scheme", scheme);
    VL_ADD_HEADER(":authority", authority);
    VL_ADD_HEADER(":path", request->path.data != NULL ? request->path.data : "");
    for (i = 0; i < request->headerCount; ++i) {
        VL_ADD_HEADER(request->headers[i].name,
                      request->headers[i].value != NULL ? request->headers[i].value : "");
    }
    if (contentLength != NULL)
        VL_ADD_HEADER("content-length", contentLength);
#undef VL_ADD_HEADER
    return count / 2;
}

static VLMuxClient *vl_mux_client_get(VLTransport *transport, VLMuxPool *pool,
                                      int download)
{
    int attempt;

    for (attempt = 0; attempt < 3; ++attempt) {
        int isNew = 0;
        VLMuxClient *client = VLMuxPoolAcquire(pool, &isNew);
        OGCoreH2Callbacks callbacks;
        int callbackCount;

        if (client == NULL)
            return NULL;
        if (isNew == 0) {
            if (VLMuxClientAwait(client) != 0)
                return client;
            VLMuxClientRelease(client);
            continue;
        }
        memset(&callbacks, 0, sizeof(callbacks));
        callbackCount = 0;
        if (transport->muxBuilder != NULL)
            callbackCount = transport->muxBuilder(transport->muxContext, download,
                                                  &callbacks);
        if (callbackCount < 1) {
            VLMuxClientAbandon(client);
            if (callbackCount <= -1)
                transport->muxFailed = 1;
            VLMuxClientRelease(client);
            return NULL;
        }
        if (VLMuxClientAttach(client, &callbacks) != 0)
            return client;
        VLMuxClientRelease(client);
        return NULL;
    }
    return NULL;
}

static int vl_setup_grpc(VLTransport *transport)
{
    const char *agent;
    const char *headers[14];
    int index = 0;
    int streamId;

    agent = transport->upload.userAgent[0] != '\0'
                ? transport->upload.userAgent
                : VLUserAgentChrome();
    headers[index++] = ":method";
    headers[index++] = "POST";
    headers[index++] = ":scheme";
    headers[index++] = transport->upload.secure != 0 ? "https" : "http";
    headers[index++] = ":path";
    headers[index++] = transport->upload.grpcPath;
    headers[index++] = ":authority";
    headers[index++] = transport->upload.authority;
    headers[index++] = "content-type";
    headers[index++] = "application/grpc";
    headers[index++] = "te";
    headers[index++] = "trailers";
    headers[index++] = "user-agent";
    headers[index++] = agent;

    if (transport->useMux != 0) {
        VLMuxClient *client = vl_mux_client_get(transport, transport->uploadPool, 0);

        transport->downloadClient = client;
        if (client == NULL)
            return 0;
        VLMuxClientSpend(client);
        transport->muxStream = VLMuxOpen(client, NULL, headers, 7, 0);
        return transport->muxStream != NULL;
    }
    transport->h2 = OGCoreH2CreateWithWindow(&transport->callbacks, 0,
                                             (int)transport->upload.initialWindow);
    if (transport->h2 == NULL)
        return 0;
    streamId = OGCoreH2Request(transport->h2, headers, 7, 0, 0);
    transport->streamId = (uint32_t)streamId;
    return streamId > 0;
}

static int vl_setup_http(VLTransport *transport)
{
    VLRequest request;
    int result = 0;

    if (transport->upload.mode != 2) {
        int length = vl_transport_random_between(transport->upload.sessionLength.low,
                                                 transport->upload.sessionLength.high);
        size_t tableLength = strlen(transport->upload.sessionTable);

        if (tableLength == 0 || length == 0) {
            uint32_t a = arc4random();
            uint32_t b = arc4random();
            uint32_t c = arc4random();
            uint32_t d = arc4random();

            snprintf(transport->sessionID, sizeof(transport->sessionID),
                     "%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-"
                     "%02x%02x%02x%02x%02x%02x",
                     a & 0xFF, (a >> 8) & 0xFF, (a >> 16) & 0xFF, (a >> 24) & 0xFF,
                     b & 0xFF, (b >> 8) & 0xFF, ((b >> 16) & 0x0F) | 0x40,
                     (b >> 24) & 0xFF, (c & 0x3F) | 0x80, (c >> 8) & 0xFF,
                     (c >> 16) & 0xFF, (c >> 24) & 0xFF, d & 0xFF,
                     (d >> 8) & 0xFF, (d >> 16) & 0xFF, (d >> 24) & 0xFF);
        } else {
            int count = length > 255 ? 255 : length;
            int i;

            for (i = 0; i < count; ++i)
                transport->sessionID[i] =
                    transport->upload.sessionTable[arc4random() % tableLength];
            transport->sessionID[count] = '\0';
        }
    }
    {
        int chunkLength = vl_transport_random_between(
            transport->upload.postChunkBytes.low, transport->upload.postChunkBytes.high);

        if (chunkLength < 1)
            chunkLength = 1000000;
        transport->maxUploadChunk = chunkLength;
    }
    VLHTTPResponseReset(&transport->httpState);

    if (transport->useMux == 0) {
        if (transport->upload.mode == 2) {
            const char *headers[112];
            int count;

            if (transport->splitFlag != 0)
                return 0;
            if (!VLRequestBuild(&transport->upload, &request,
                                transport->upload.uploadMethod, NULL, NULL, 1,
                                NULL, 0)) {
                VLRequestFree(&request);
                return 0;
            }
            if (transport->upload.useHTTP11 != 0) {
                result = VLHTTPWriteRequest(&transport->callbacks, &request,
                                            transport->upload.authority,
                                            "Transfer-Encoding: chunked\r\n", NULL, 0);
            } else {
                transport->h2 = OGCoreH2Create(&transport->callbacks, 0);
                if (transport->h2 != NULL) {
                    count = vl_transport_h2_headers(
                        &request,
                        transport->upload.secure != 0 ? "https" : "http",
                        transport->upload.authority, NULL, headers, 112);
                    if (count > 0) {
                        int streamId = OGCoreH2Request(transport->h2, headers,
                                                       (uint32_t)count, 0, 0);
                        transport->streamId = (uint32_t)streamId;
                        result = streamId > 0;
                    }
                }
            }
            VLRequestFree(&request);
            return result;
        }
        if (!VLRequestBuild(&transport->download, &request, "GET",
                            transport->sessionID, NULL, 0, NULL, 0)) {
            VLRequestFree(&request);
            return 0;
        }
        if (transport->download.useHTTP11 != 0) {
            result = VLHTTPWriteRequest(&transport->callbacks, &request,
                                        transport->download.authority, NULL, NULL, 0);
        } else {
            const char *headers[112];
            int count;

            transport->h2 = OGCoreH2Create(&transport->callbacks, 0);
            if (transport->h2 != NULL) {
                count = vl_transport_h2_headers(
                    &request,
                    transport->download.secure != 0 ? "https" : "http",
                    transport->download.authority, NULL, headers, 112);
                if (count > 0) {
                    int streamId = OGCoreH2Request(transport->h2, headers,
                                                   (uint32_t)count, 1, 0);
                    transport->streamId = (uint32_t)streamId;
                    result = streamId > 0;
                }
            }
        }
        if (result == 0) {
            VLRequestFree(&request);
            return 0;
        }
        if (transport->splitFlag != 0 && transport->upload.useHTTP11 == 0) {
            transport->h2Split = OGCoreH2Create(&transport->splitCallbacks, 0);
            if (transport->h2Split == NULL) {
                VLRequestFree(&request);
                return 0;
            }
        }
        if (transport->upload.mode == 1) {
            const char *headers[112];
            int count;

            VLRequestFree(&request);
            if (!VLRequestBuild(&transport->upload, &request,
                                transport->upload.uploadMethod, transport->sessionID,
                                NULL, 1, NULL, 0)) {
                VLRequestFree(&request);
                return 0;
            }
            if (transport->upload.useHTTP11 == 0) {
                OGCoreH2 *h2 = transport->h2Split != NULL && transport->splitFlag != 0
                                   ? transport->h2Split
                                   : transport->h2;
                count = vl_transport_h2_headers(
                    &request,
                    transport->upload.secure != 0 ? "https" : "http",
                    transport->upload.authority, NULL, headers, 112);
                if (h2 != NULL && count > 0) {
                    int streamId = OGCoreH2Request(h2, headers, (uint32_t)count, 0, 1);
                    transport->splitStreamId = (uint32_t)streamId;
                    result = streamId > 0;
                } else {
                    result = 0;
                }
            } else {
                if (transport->splitActive == 0) {
                    if (transport->splitBuilder == NULL ||
                        transport->splitBuilder(transport->splitContext,
                                                &transport->splitCallbacks) == 0) {
                        VLRequestFree(&request);
                        return 0;
                    }
                    transport->splitActive = 1;
                    VLHTTPResponseReset(&transport->splitHttpState);
                    transport->splitRequestCount = 0;
                    transport->setupResult = 0;
                }
                result = VLHTTPWriteRequest(&transport->splitCallbacks, &request,
                                            transport->upload.authority,
                                            "Transfer-Encoding: chunked\r\n", NULL,
                                            0) != 0;
                transport->setupResult = result;
            }
            VLRequestFree(&request);
            return result;
        }
        VLRequestFree(&request);
        return result;
    }

    {
        VLMuxPool *pool = transport->downloadPool != NULL ? transport->downloadPool
                                                          : transport->uploadPool;
        VLMuxClient *client = vl_mux_client_get(transport, pool,
                                                transport->downloadPool != NULL);
        const char *headers[112];
        int count;

        transport->downloadClient = client;
        if (client == NULL)
            return 0;
        VLMuxClientSpend(client);
        if (transport->upload.mode == 2) {
            if (transport->downloadPool != NULL)
                return 0;
            if (!VLRequestBuild(&transport->upload, &request,
                                transport->upload.uploadMethod, NULL, NULL, 1,
                                NULL, 0)) {
                VLRequestFree(&request);
                return 0;
            }
            count = vl_transport_h2_headers(
                &request, transport->upload.secure != 0 ? "https" : "http",
                transport->upload.authority, NULL, headers, 112);
            transport->muxStream = count > 0 ? VLMuxOpen(client, NULL, headers,
                                                         count, 0)
                                             : NULL;
            VLRequestFree(&request);
            return transport->muxStream != NULL;
        }
        if (!VLRequestBuild(&transport->download, &request, "GET",
                            transport->sessionID, NULL, 0, NULL, 0)) {
            VLRequestFree(&request);
            return 0;
        }
        count = vl_transport_h2_headers(
            &request, transport->download.secure != 0 ? "https" : "http",
            transport->download.authority, NULL, headers, 112);
        transport->muxStream = count > 0 ? VLMuxOpen(client, NULL, headers, count, 1)
                                         : NULL;
        VLRequestFree(&request);
        if (transport->muxStream == NULL)
            return 0;
        if (transport->downloadPool != NULL) {
            transport->uploadClient = vl_mux_client_get(transport,
                                                        transport->uploadPool, 0);
            if (transport->uploadClient == NULL)
                return 0;
        } else {
            transport->uploadClient = transport->downloadClient;
        }
        result = 1;
        if (transport->upload.mode == 1) {
            VLMuxClientSpend(transport->uploadClient);
            if (!VLRequestBuild(&transport->upload, &request,
                                transport->upload.uploadMethod, transport->sessionID,
                                NULL, 1, NULL, 0)) {
                VLRequestFree(&request);
                return 0;
            }
            count = vl_transport_h2_headers(
                &request, transport->upload.secure != 0 ? "https" : "http",
                transport->upload.authority, NULL, headers, 112);
            transport->muxStreamSplit =
                count > 0 ? VLMuxOpen(transport->uploadClient, transport->muxStream,
                                      headers, count, 0)
                          : NULL;
            VLRequestFree(&request);
            result = transport->muxStreamSplit != NULL;
        }
        return result;
    }
}

static int vl_transport_flush_output(VLTransport *transport)
{
    uint32_t chunk = (uint32_t)transport->maxUploadChunk;
    int low;
    int high;

    if ((uint32_t)transport->outputLength < chunk)
        chunk = (uint32_t)transport->outputLength;
    if (chunk == 0)
        return 1;
    if (vl_xhttp_post(transport, transport->output, chunk) == 0) {
        transport->failed = 1;
        return 0;
    }
    memmove(transport->output, transport->output + chunk,
            transport->outputLength - chunk);
    transport->outputLength -= chunk;
    transport->lastSendAt = vl_transport_now_ms();
    low = transport->upload.postIntervalMs.low;
    high = transport->upload.postIntervalMs.high;
    if (high > low)
        low += (int)(arc4random() % (unsigned int)(high - low + 1));
    transport->sendInterval = low;
    return 1;
}

static int vl_http_pump(VLTransport *transport, int blocking)
{
    int timeout = blocking != 0 ? 10000 : 0;
    int requestCount;

    if (transport->splitActive == 0)
        return 1;
    do {
        int readable = 0;
        int count;
        char buffer[4096];

        if (transport->splitRequestCount <= 0) {
            if (transport->upload.mode != 1)
                break;
        }
        if (transport->splitCallbacks.pending != NULL &&
            transport->splitCallbacks.pending(transport->splitCallbacks.context) != 0) {
            readable = 1;
        } else {
            int descriptor;
            struct pollfd polled;

            if (transport->splitCallbacks.descriptor == NULL)
                return 1;
            descriptor = transport->splitCallbacks.descriptor(
                transport->splitCallbacks.context);
            if (descriptor < 0)
                return 1;
            polled.fd = descriptor;
            polled.events = POLLIN;
            polled.revents = 0;
            readable = poll(&polled, 1, timeout) > 0;
        }
        if (readable == 0)
            return blocking != 0 ? 0 : 1;
        if (transport->splitCallbacks.read == NULL)
            return 0;
        count = transport->splitCallbacks.read(transport->splitCallbacks.context,
                                               buffer, sizeof(buffer));
        if (count == -2)
            continue;
        if (count < 1)
            return 0;
        {
            int position = 0;

            while (position < count) {
                int error = 0;
                size_t consumed = VLHTTPResponseParse(
                    &transport->splitHttpState, (const uint8_t *)buffer + position,
                    (size_t)(count - position), NULL, NULL, &error);
                int status;

                if (error != 0)
                    return 0;
                status = transport->splitHttpState.status;
                if (status != 0 && status != 200)
                    return 0;
                if (transport->splitHttpState.state == 7) {
                    if (status != 200)
                        return 0;
                    if (transport->splitRequestCount >= 1)
                        transport->splitRequestCount -= 1;
                    VLHTTPResponseReset(&transport->splitHttpState);
                }
                position += (int)consumed;
                if (consumed == 0 && transport->splitHttpState.state != 0 &&
                    transport->splitHttpState.state != 7)
                    break;
            }
        }
        if (blocking != 0) {
            requestCount = transport->splitRequestCount;
            if (requestCount <= 7)
                return 1;
        }
    } while (transport->splitActive != 0);
    return 1;
}

static int vl_xhttp_post(VLTransport *transport, const void *data, size_t length)
{
    VLRequest request;
    char sequenceText[24];
    char contentLength[48];
    int dataPlacement = transport->upload.dataPlacement;
    int placementOffset = dataPlacement - 2;
    int result = 0;
    int inlineData = placementOffset < 2;
    uint64_t sequence = transport->sequence;

    transport->sequence = sequence + 1;
    snprintf(sequenceText, sizeof(sequenceText), "%llu",
             (unsigned long long)sequence);
    if (!VLRequestBuild(&transport->upload, &request, transport->upload.uploadMethod,
                        transport->sessionID, sequenceText, 0,
                        inlineData != 0 ? data : NULL,
                        inlineData != 0 ? length : 0)) {
        VLRequestFree(&request);
        return 0;
    }
    if (placementOffset <= 1)
        VLRequestSetHeader(&request, "cache-control", "no-store");

    if (transport->useMux != 0) {
        VLMuxClient *client = transport->uploadClient;
        size_t bodyLength = placementOffset < 2 ? 0 : length;
        const char *headers[112];
        int count;

        if (VLMuxClientSpend(client) == 0) {
            VLMuxClient *replacement = vl_mux_client_get(transport,
                                                         transport->uploadPool, 0);
            if (replacement != NULL) {
                if (client != transport->downloadClient)
                    VLMuxClientRelease(client);
                transport->uploadClient = replacement;
                client = replacement;
            }
        }
        snprintf(contentLength, sizeof(contentLength), "%zu", bodyLength);
        count = vl_transport_h2_headers(
            &request, transport->upload.secure != 0 ? "https" : "http",
            transport->upload.authority, contentLength, headers, 112);
        if (request.error == 0 && count > 0)
            result = VLMuxPost(client, transport->muxStream, headers, count, data,
                               bodyLength) != 0;
    } else if (transport->upload.useHTTP11 != 0) {
        size_t bodyLength = placementOffset < 2 ? 0 : length;
        const void *body = placementOffset < 2 ? NULL : data;
        int attempt;

        snprintf(contentLength, sizeof(contentLength), "Content-Length: %zu\r\n",
                 bodyLength);
        for (attempt = 0; attempt < 2; ++attempt) {
            int hadActive = transport->splitActive;

            if (transport->splitActive != 0) {
                if (transport->splitRequestCount >= 16 &&
                    vl_http_pump(transport, 1) == 0) {
                    if (transport->splitActive != 0) {
                        if (transport->splitCallbacks.close != NULL)
                            transport->splitCallbacks.close(
                                transport->splitCallbacks.context);
                        transport->splitActive = 0;
                    }
                    continue;
                }
            } else {
                if (transport->splitBuilder == NULL ||
                    transport->splitBuilder(transport->splitContext,
                                            &transport->splitCallbacks) == 0) {
                    result = 0;
                    break;
                }
                transport->splitActive = 1;
                VLHTTPResponseReset(&transport->splitHttpState);
                transport->splitRequestCount = 0;
                transport->setupResult = 0;
            }
            if (VLHTTPWriteRequest(&transport->splitCallbacks, &request,
                                   transport->upload.authority, contentLength, body,
                                   bodyLength) != 0) {
                transport->splitRequestCount += 1;
                result = vl_http_pump(transport, 0);
                if (result != 0)
                    break;
                if (transport->splitActive != 0) {
                    if (transport->splitCallbacks.close != NULL)
                        transport->splitCallbacks.close(
                            transport->splitCallbacks.context);
                    transport->splitActive = 0;
                }
            } else {
                if (transport->splitActive != 0) {
                    if (transport->splitCallbacks.close != NULL)
                        transport->splitCallbacks.close(
                            transport->splitCallbacks.context);
                    transport->splitActive = 0;
                }
                result = 0;
                if (hadActive == 0)
                    break;
            }
        }
    } else {
        OGCoreH2 *h2 = transport->splitFlag != 0 && transport->h2Split != NULL
                           ? transport->h2Split
                           : transport->h2;
        size_t bodyLength = placementOffset < 2 ? 0 : length;
        const char *headers[112];
        int count;
        int endStream = placementOffset < 2 || length == 0;
        int streamId;

        snprintf(contentLength, sizeof(contentLength), "%zu", bodyLength);
        count = vl_transport_h2_headers(
            &request, transport->upload.secure != 0 ? "https" : "http",
            transport->upload.authority, contentLength, headers, 112);
        streamId = (h2 != NULL && count > 0)
                       ? OGCoreH2Request(h2, headers, (uint32_t)count, endStream, 1)
                       : 0;
        if (streamId > 0 && placementOffset >= 2) {
            if (length == 0) {
                result = 1;
            } else {
                result = OGCoreH2Send(h2, (uint32_t)streamId, data, length, 1) != 0;
                if (result == 0)
                    result = 0;
            }
        } else if (streamId > 0) {
            result = 1;
        }
        if (result != 0 && transport->splitFlag != 0 && transport->h2Split != NULL) {
            struct pollfd polled;

            polled.fd = OGCoreH2Descriptor(transport->h2Split);
            polled.events = POLLIN;
            for (;;) {
                int pumped;

                polled.revents = 0;
                if (OGCoreH2Pending(transport->h2Split) == 0 &&
                    (polled.fd < 0 || poll(&polled, 1, 0) < 1))
                    break;
                pumped = OGCoreH2Pump(transport->h2Split);
                if (pumped != 0) {
                    if (pumped == -2)
                        break;
                    if (pumped != -1)
                        continue;
                }
                transport->failed = 1;
                break;
            }
        }
        if (transport->failed != 0)
            result = 0;
    }
    VLRequestFree(&request);
    return result;
}

static int vl_transport_write_grpc(VLTransport *transport, const uint8_t *bytes,
                                   size_t length)
{
    size_t offset = 0;

    while (offset < length) {
        uint8_t frame[16];
        size_t chunk = length - offset;
        size_t varintLength = 0;
        size_t messageLength;
        size_t totalLength;
        uint8_t *message;
        uint32_t value;
        int result;

        if (chunk > 0x10000u)
            chunk = 0x10000u;
        frame[5] = 10;
        value = (uint32_t)chunk;
        while (value >= 0x80u) {
            frame[6 + varintLength++] = (uint8_t)(value | 0x80u);
            value >>= 7;
        }
        frame[6 + varintLength++] = (uint8_t)value;
        messageLength = 1 + varintLength + chunk;
        frame[0] = 0;
        frame[1] = (uint8_t)(messageLength >> 24);
        frame[2] = (uint8_t)(messageLength >> 16);
        frame[3] = (uint8_t)(messageLength >> 8);
        frame[4] = (uint8_t)messageLength;
        totalLength = 5 + messageLength;
        message = (uint8_t *)malloc(totalLength);
        if (message == NULL) {
            transport->failed = 1;
            return 0;
        }
        memcpy(message, frame, 6 + varintLength);
        memcpy(message + 6 + varintLength, bytes + offset, chunk);
        if (transport->useMux != 0) {
            result = VLMuxSend(transport->muxStream, message, totalLength, 0);
        } else {
            result = OGCoreH2Send(transport->h2, transport->streamId, message,
                                  totalLength, 0);
        }
        free(message);
        if (result == 0) {
            transport->failed = 1;
            return 0;
        }
        offset += chunk;
    }
    return 1;
}

int VLTransportWrite(VLTransport *transport, const void *data, size_t length)
{
    const uint8_t *bytes = (const uint8_t *)data;

    if (transport == NULL || transport->failed != 0)
        return 0;
    if (length == 0)
        return 1;
    if (transport->upload.kind == 1)
        return vl_transport_write_grpc(transport, bytes, length);

    if (transport->upload.mode == 1) {
        int result;

        if (transport->useMux != 0) {
            result = VLMuxSend(transport->muxStreamSplit, data, length, 0);
        } else if (transport->upload.useHTTP11 != 0) {
            result = 0;
            if (transport->splitActive != 0) {
                if (VLHTTPWriteChunk(&transport->splitCallbacks, data, length) != 0)
                    result = vl_http_pump(transport, 0);
            }
        } else {
            OGCoreH2 *h2 = transport->splitFlag != 0 && transport->h2Split != NULL
                               ? transport->h2Split
                               : transport->h2;
            result = OGCoreH2Send(h2, transport->splitStreamId, data, length, 0);
        }
        if (result == 0) {
            transport->failed = 1;
            return 0;
        }
        if (transport->upload.useHTTP11 == 0 && transport->useMux == 0) {
            if (transport->splitFlag != 0 && transport->h2Split != NULL) {
                struct pollfd polled;

                polled.fd = OGCoreH2Descriptor(transport->h2Split);
                polled.events = POLLIN;
                for (;;) {
                    int pumped;

                    polled.revents = 0;
                    if (OGCoreH2Pending(transport->h2Split) == 0 &&
                        (polled.fd < 0 || poll(&polled, 1, 0) < 1))
                        break;
                    pumped = OGCoreH2Pump(transport->h2Split);
                    if (pumped != 0) {
                        if (pumped == -2)
                            break;
                        if (pumped != -1)
                            continue;
                    }
                    transport->failed = 1;
                    break;
                }
            }
            if (transport->failed != 0)
                return 0;
        }
        return 1;
    }
    if (transport->upload.mode == 2) {
        int result;

        if (transport->useMux != 0)
            result = VLMuxSend(transport->muxStream, data, length, 0);
        else if (transport->upload.useHTTP11 != 0)
            result = VLHTTPWriteChunk(&transport->callbacks, data, length);
        else
            result = OGCoreH2Send(transport->h2, transport->streamId, data, length, 0);
        if (result == 0) {
            transport->failed = 1;
            return 0;
        }
        return 1;
    }
    if (transport->upload.postIntervalMs.high < 1) {
        size_t offset = 0;

        while (offset < length) {
            size_t chunk = length - offset;

            if (chunk > (size_t)transport->maxUploadChunk)
                chunk = (size_t)transport->maxUploadChunk;
            if (chunk == 0)
                break;
            if (vl_xhttp_post(transport, bytes + offset, chunk) == 0) {
                transport->failed = 1;
                return 0;
            }
            offset += chunk;
        }
        return 1;
    }
    {
        size_t offset = 0;

        while (offset < length) {
            if (transport->outputLength == 0x40000u) {
                if (transport->lastSendAt != 0) {
                    int64_t deadline = transport->lastSendAt + transport->sendInterval;
                    int64_t now = vl_transport_now_ms();

                    if (now < deadline)
                        usleep((useconds_t)(1000 * (deadline - now)));
                }
                if (vl_transport_flush_output(transport) == 0)
                    return 0;
            } else {
                size_t room = 0x40000u - transport->outputLength;
                size_t count = length - offset;
                size_t needed;

                if (count > room)
                    count = room;
                needed = transport->outputLength + count;
                if (needed > transport->outputCapacity) {
                    size_t capacity = transport->outputCapacity != 0
                                          ? transport->outputCapacity
                                          : 0x4000u;
                    uint8_t *grown;

                    while (capacity < needed)
                        capacity *= 2;
                    if (capacity > 0x40000u)
                        capacity = 0x40000u;
                    if (capacity < needed)
                        goto fail;
                    grown = (uint8_t *)realloc(transport->output, capacity);
                    if (grown == NULL)
                        goto fail;
                    transport->output = grown;
                    transport->outputCapacity = capacity;
                }
                memcpy(transport->output + transport->outputLength, bytes + offset,
                       count);
                transport->outputLength += count;
                offset += count;
            }
        }
        if (transport->lastSendAt == 0)
            return vl_transport_flush_output(transport);
        {
            int64_t deadline = transport->lastSendAt + transport->sendInterval;
            int64_t now = vl_transport_now_ms();

            if (now < deadline)
                return 1;
        }
        return vl_transport_flush_output(transport);
    }
fail:
    transport->failed = 1;
    return 0;
}

int VLTransportPending(VLTransport *transport)
{
    if (transport == NULL)
        return 0;
    if (transport->input.length > transport->input.offset)
        return 1;
    if (transport->useMux == 0) {
        if (transport->h2 != NULL) {
            if (OGCoreH2Buffered(transport->h2, transport->streamId) != 0)
                return 1;
            return OGCoreH2Pending(transport->h2) != 0;
        }
        if (transport->callbacks.pending == NULL)
            return 0;
        return transport->callbacks.pending(transport->callbacks.context) != 0;
    }
    return 0;
}

int VLTransportDescriptor(VLTransport *transport)
{
    if (transport == NULL || transport->muxStream == NULL)
        return -1;
    return VLMuxDescriptor(transport->muxStream);
}

static int vl_transport_read_h2(VLTransport *transport, void *output, size_t capacity,
                                int *result)
{
    uint8_t temporary[0x4000];
    int pumped = 0;

    *result = 0;
    for (;;) {
        int status;
        int received;

        if (transport->useMux != 0)
            status = VLMuxStatus(transport->muxStream);
        else
            status = OGCoreH2Status(transport->h2, transport->streamId);
        if (status != 0 && status != 200)
            return -1;
        if (transport->useMux != 0)
            received = VLMuxReceive(transport->muxStream, temporary, sizeof(temporary));
        else
            received = OGCoreH2Receive(transport->h2, transport->streamId, temporary,
                                       sizeof(temporary));
        if (received < 1) {
            if (received == -1)
                return -1;
            if (received != 0) {
                if (pumped == 0 && transport->useMux == 0) {
                    int pumpResult = OGCoreH2Pump(transport->h2);

                    if (pumpResult == 0) {
                        *result = 0;
                        return 0;
                    }
                    if (pumpResult == -2) {
                        *result = -2;
                        return 0;
                    }
                    if (pumpResult == -1)
                        return -1;
                    pumped = 1;
                    continue;
                }
                *result = -2;
                return 0;
            }
            *result = 0;
            if (transport->upload.kind != 1)
                return 0;
            {
                int grpcStatus = transport->useMux != 0
                                     ? VLMuxGRPCStatus(transport->muxStream)
                                     : OGCoreH2GRPCStatus(transport->h2,
                                                          transport->streamId);
                *result = grpcStatus > 0 ? -1 : 0;
            }
            return *result < 0 ? -1 : 0;
        }
        if (transport->upload.kind != 1) {
            size_t available;
            size_t count;

            if (vl_transport_append_input(transport, temporary, (size_t)received) == 0)
                return -1;
            available = transport->input.length - transport->input.offset;
            count = capacity < available ? capacity : available;
            memcpy(output, transport->input.data + transport->input.offset, count);
            transport->input.offset += count;
            *result = (int)count;
            return 0;
        }
        {
            size_t newLength = transport->grpcLength + (size_t)received;
            size_t required = newLength + 1;
            uint8_t *grown;

            if (required > transport->grpcCapacity) {
                size_t capacityValue = transport->grpcCapacity != 0
                                           ? transport->grpcCapacity
                                           : 0x8000u;

                while (capacityValue < required) {
                    if (capacityValue > 0x410005u)
                        return -1;
                    capacityValue *= 2;
                }
                if (capacityValue > 0x410005u)
                    return -1;
                grown = (uint8_t *)realloc(transport->grpcData, capacityValue);
                if (grown == NULL)
                    return -1;
                transport->grpcData = grown;
                transport->grpcCapacity = capacityValue;
            }
            memcpy(transport->grpcData + transport->grpcLength, temporary,
                   (size_t)received);
            transport->grpcLength = newLength;
            while (transport->grpcLength >= 5 && transport->grpcData[0] == 0) {
                uint32_t messageLength = ((uint32_t)transport->grpcData[1] << 24) |
                                         ((uint32_t)transport->grpcData[2] << 16) |
                                         ((uint32_t)transport->grpcData[3] << 8) |
                                         transport->grpcData[4];
                size_t frameLength;
                size_t position;
                int failed = 0;

                if (messageLength > 0x400000u)
                    break;
                frameLength = (size_t)messageLength + 5;
                if (transport->grpcLength < frameLength)
                    break;
                position = 5;
                while (position < frameLength) {
                    uint64_t tag = 0;
                    uint64_t high = 0;
                    int shift = 0;
                    uint8_t byte;
                    int continuation = 1;

                    while (position < frameLength && shift <= 63) {
                        byte = transport->grpcData[position++];
                        tag |= (uint64_t)(byte & 0x7F) << shift;
                        shift += 7;
                        if ((byte & 0x80) == 0) {
                            continuation = 0;
                            break;
                        }
                    }
                    if (continuation != 0) {
                        failed = 1;
                        break;
                    }
                    high = tag >> 32;
                    switch ((uint32_t)tag & 7u) {
                        case 0:
                            while (position < frameLength) {
                                byte = transport->grpcData[position++];
                                if ((byte & 0x80) == 0)
                                    goto field_done;
                            }
                            failed = 1;
                            break;
                        case 1:
                            position += 8;
                            if (position > frameLength)
                                failed = 1;
                            break;
                        case 2: {
                            uint64_t size = 0;
                            int sizeShift = 0;
                            int sizeContinuation = 1;

                            while (position < frameLength && sizeShift <= 63) {
                                byte = transport->grpcData[position++];
                                size |= (uint64_t)(byte & 0x7F) << sizeShift;
                                sizeShift += 7;
                                if ((byte & 0x80) == 0) {
                                    sizeContinuation = 0;
                                    break;
                                }
                            }
                            if (sizeContinuation != 0 ||
                                (size >> 32) != 0 ||
                                (uint64_t)size > frameLength - position) {
                                failed = 1;
                                break;
                            }
                            if (((((uint32_t)tag) & 0xFFFFFFF8u) ^ 8u) == 0 &&
                                high == 0) {
                                if (vl_transport_append_input(transport,
                                                              transport->grpcData +
                                                                  position,
                                                              (size_t)size) == 0) {
                                    failed = 1;
                                    break;
                                }
                            }
                            position += (size_t)size;
                            break;
                        }
                        case 5:
                            position += 4;
                            if (position > frameLength)
                                failed = 1;
                            break;
                        default:
                            failed = 1;
                            break;
                    }
field_done:
                    if (failed != 0)
                        break;
                    if (position > frameLength) {
                        failed = 1;
                        break;
                    }
                }
                if (failed != 0)
                    return -1;
                memmove(transport->grpcData, transport->grpcData + frameLength,
                        transport->grpcLength - frameLength);
                transport->grpcLength -= frameLength;
            }
            if (transport->input.length > transport->input.offset) {
                size_t available = transport->input.length - transport->input.offset;
                size_t count = capacity < available ? capacity : available;

                memcpy(output, transport->input.data + transport->input.offset, count);
                transport->input.offset += count;
                *result = (int)count;
                return 0;
            }
        }
    }
}

static int vl_transport_input_callback(void *context, const void *data,
                                        size_t length)
{
    return vl_transport_append_input((VLTransport *)context, data, length);
}

size_t VLTransportRead(VLTransport *transport, void *buffer, size_t capacity)
{
    uint8_t temporary[0x4000];
    int result = 0;

    if (transport == NULL)
        return (size_t)-1;
    if (transport->input.length > transport->input.offset) {
        size_t available = transport->input.length - transport->input.offset;
        size_t count = capacity < available ? capacity : available;

        memcpy(buffer, transport->input.data + transport->input.offset, count);
        transport->input.offset += count;
        return count;
    }
    if (transport->failed != 0)
        return (size_t)-1;

    if (transport->h2 != NULL || transport->useMux != 0) {
        if (vl_transport_read_h2(transport, buffer, capacity, &result) != 0) {
            transport->failed = 1;
            result = -1;
        }
    } else {
        if (transport->doneFlag == 0) {
            int received = transport->callbacks.read != NULL
                               ? transport->callbacks.read(
                                     transport->callbacks.context, temporary,
                                     sizeof(temporary))
                               : -1;

            result = -2;
            if (received != -2) {
                if (received < 1) {
                    if (received != 0 || transport->httpState.state != 6) {
                        if (received != 0)
                            result = -1;
                        else
                            result = 0;
                        goto postprocess;
                    }
                } else {
                    int position = 0;

                    while (position < received) {
                        int error = 0;
                        size_t consumed = VLHTTPResponseParse(
                            &transport->httpState,
                            temporary + position, (size_t)(received - position),
                            vl_transport_input_callback, transport, &error);
                        int status;

                        if (error != 0) {
                            transport->failed = 1;
                            result = -1;
                            goto postprocess;
                        }
                        status = transport->httpState.status;
                        if (status != 0 && status != 200) {
                            transport->failed = 1;
                            result = -1;
                            goto postprocess;
                        }
                        position += (int)consumed;
                        if (transport->httpState.state == 7) {
                            transport->doneFlag = 1;
                            break;
                        }
                    }
                }
                if (transport->input.length > transport->input.offset) {
                    size_t available = transport->input.length - transport->input.offset;
                    size_t count = capacity < available ? capacity : available;

                    memcpy(buffer, transport->input.data + transport->input.offset,
                           count);
                    transport->input.offset += count;
                    result = (int)count;
                    goto postprocess;
                }
                result = -2;
                if (transport->doneFlag != 0)
                    result = 0;
            }
        } else {
            result = 0;
        }
    }
postprocess:
    if (transport->h2Split != NULL) {
        if (transport->splitFlag != 0) {
            struct pollfd polled;

            polled.fd = OGCoreH2Descriptor(transport->h2Split);
            polled.events = POLLIN;
            for (;;) {
                int pumped;

                polled.revents = 0;
                if (OGCoreH2Pending(transport->h2Split) == 0 &&
                    (polled.fd < 0 || poll(&polled, 1, 0) < 1))
                    break;
                pumped = OGCoreH2Pump(transport->h2Split);
                if (pumped != 0) {
                    if (pumped == -2)
                        break;
                    if (pumped != -1)
                        continue;
                }
                transport->failed = 1;
                break;
            }
        }
        if (transport->failed == 0)
            return (size_t)result;
        return (size_t)-1;
    }
    if (transport->splitActive != 0 && vl_http_pump(transport, 0) == 0) {
        transport->failed = 1;
        return (size_t)-1;
    }
    return (size_t)result;
}

int VLTransportTick(VLTransport *transport)
{
    if (transport == NULL || transport->failed != 0)
        return 0;
    if (transport->outputLength != 0) {
        int64_t now = vl_transport_now_ms();

        if (transport->lastSendAt == 0 ||
            now >= transport->lastSendAt + transport->sendInterval) {
            if (vl_transport_flush_output(transport) == 0)
                return 0;
        }
    }
    if (transport->h2Split != NULL && transport->splitFlag != 0) {
        struct pollfd polled;

        polled.fd = OGCoreH2Descriptor(transport->h2Split);
        polled.events = POLLIN;
        for (;;) {
            int pumped;

            polled.revents = 0;
            if (OGCoreH2Pending(transport->h2Split) == 0 &&
                (polled.fd < 0 || poll(&polled, 1, 0) < 1))
                break;
            pumped = OGCoreH2Pump(transport->h2Split);
            if (pumped != 0) {
                if (pumped == -2)
                    break;
                if (pumped != -1)
                    continue;
            }
            transport->failed = 1;
            return 0;
        }
    }
    if (transport->failed != 0)
        return 0;
    if (transport->h2 != NULL && transport->upload.keepAlivePeriod >= 1) {
        int64_t pingAge = OGCoreH2PingAgeMillis(transport->h2);
        int alive = 0;

        if (pingAge < 0) {
            if (OGCoreH2IdleMillis(transport->h2) >=
                1000LL * transport->upload.keepAlivePeriod) {
                alive = OGCoreH2SendPing(transport->h2);
            } else {
                alive = 1;
            }
        } else {
            int64_t timeout = transport->upload.healthCheckTimeout >= 1
                                  ? 1000LL * transport->upload.healthCheckTimeout
                                  : 15000LL;

            alive = pingAge < timeout;
        }
        if (alive == 0) {
            transport->failed = 1;
            return 0;
        }
    }
    if (transport->h2Split != NULL && transport->upload.keepAlivePeriod >= 1) {
        int64_t pingAge = OGCoreH2PingAgeMillis(transport->h2Split);
        int alive = 0;

        if (pingAge >= 0) {
            int64_t timeout = transport->upload.healthCheckTimeout >= 1
                                  ? 1000LL * transport->upload.healthCheckTimeout
                                  : 15000LL;

            alive = pingAge < timeout;
        } else if (OGCoreH2IdleMillis(transport->h2Split) <
                   1000LL * transport->upload.keepAlivePeriod) {
            alive = 1;
        } else {
            alive = OGCoreH2SendPing(transport->h2Split);
        }
        if (alive == 0) {
            transport->failed = 1;
            return 0;
        }
    }
    return 1;
}

int VLTransportTimerMillis(VLTransport *transport)
{
    int64_t best = -1;
    int64_t now;

    if (transport == NULL || transport->failed != 0)
        return -1;
    if (transport->outputLength != 0) {
        if (transport->lastSendAt != 0) {
            int64_t deadline = transport->lastSendAt + transport->sendInterval;
            now = vl_transport_now_ms();
            if (deadline > now)
                best = deadline - now;
            else
                best = 0;
        } else {
            best = 0;
        }
    } else {
        best = -1;
    }
    if (transport->h2 != NULL && transport->upload.keepAlivePeriod >= 1) {
        int64_t pingAge = OGCoreH2PingAgeMillis(transport->h2);
        int64_t delta = -1;

        if (pingAge < 0) {
            int64_t timeout = 1000LL * transport->upload.keepAlivePeriod;
            int64_t idle = OGCoreH2IdleMillis(transport->h2);

            if (idle < timeout)
                delta = timeout - idle;
            else
                delta = 0;
        } else {
            int64_t timeout = transport->upload.healthCheckTimeout >= 1
                                  ? 1000LL * transport->upload.healthCheckTimeout
                                  : 15000LL;

            if (pingAge < timeout)
                delta = timeout - pingAge;
            else
                delta = 0;
        }
        if (delta >= 0 && (best < 0 || delta < best))
            best = delta;
    }
    if (transport->h2Split != NULL && transport->upload.keepAlivePeriod >= 1) {
        int64_t pingAge = OGCoreH2PingAgeMillis(transport->h2Split);
        int64_t delta = -1;

        if (pingAge < 0) {
            int64_t timeout = 1000LL * transport->upload.keepAlivePeriod;
            int64_t idle = OGCoreH2IdleMillis(transport->h2Split);

            if (idle < timeout)
                delta = timeout - idle;
            else
                delta = 0;
        } else {
            int64_t timeout = transport->upload.healthCheckTimeout >= 1
                                  ? 1000LL * transport->upload.healthCheckTimeout
                                  : 15000LL;

            if (pingAge < timeout)
                delta = timeout - pingAge;
            else
                delta = 0;
        }
        if (delta >= 0 && (best < 0 || delta < best))
            best = delta;
    }
    if (best > 2000000000LL)
        return 2000000000;
    return (int)best;
}

static void vl_transport_reset_http(VLTransport *transport)
{
    VLHTTPResponseReset(&transport->httpState);
}

VLTransport *VLTransportCreate(const void *options, const OGCoreH2Callbacks *callbacks,
                               VLTransportSplitBuilder splitBuilder, void *splitContext)
{
    VLTransport *transport;
    int result;

    if (options == NULL || callbacks == NULL)
        return NULL;
    transport = (VLTransport *)calloc(1, sizeof(*transport));
    if (transport == NULL)
        return NULL;
    transport->upload = *(const VLTransportOptionsC *)options;
    transport->download = *(const VLTransportOptionsC *)options;
    transport->callbacks = *callbacks;
    transport->splitBuilder = splitBuilder;
    transport->splitContext = splitContext;
    vl_transport_normalize_path(&transport->upload);
    vl_transport_normalize_path(&transport->download);
    vl_transport_reset_http(transport);
    if (transport->upload.kind == 1)
        result = vl_setup_grpc(transport);
    else
        result = vl_setup_http(transport);
    if (result == 0) {
        VLTransportDestroy(transport);
        return NULL;
    }
    return transport;
}

VLTransport *VLTransportCreateSplit(const void *uploadOptions, const void *downloadOptions,
                                    const OGCoreH2Callbacks *callbacks,
                                    const OGCoreH2Callbacks *splitCallbacks,
                                    VLTransportSplitBuilder splitBuilder, void *splitContext)
{
    VLTransport *transport;
    int result;

    if (uploadOptions == NULL || downloadOptions == NULL || callbacks == NULL ||
        splitCallbacks == NULL)
        return NULL;
    transport = (VLTransport *)calloc(1, sizeof(*transport));
    if (transport == NULL) {
        if (splitCallbacks->close != NULL)
            splitCallbacks->close(splitCallbacks->context);
        return NULL;
    }
    transport->upload = *(const VLTransportOptionsC *)uploadOptions;
    transport->download = *(const VLTransportOptionsC *)downloadOptions;
    transport->download.kind = 2;
    transport->download.mode = transport->upload.mode;
    transport->splitFlag = 1;
    transport->callbacks = *callbacks;
    transport->splitCallbacks = *splitCallbacks;
    transport->splitActive = 1;
    VLHTTPResponseReset(&transport->splitHttpState);
    transport->splitBuilder = splitBuilder;
    transport->splitContext = splitContext;
    if (transport->upload.kind != 2) {
        VLTransportDestroy(transport);
        return NULL;
    }
    vl_transport_normalize_path(&transport->upload);
    vl_transport_normalize_path(&transport->download);
    vl_transport_reset_http(transport);
    if (transport->upload.kind == 1)
        result = vl_setup_grpc(transport);
    else
        result = vl_setup_http(transport);
    if (result == 0) {
        VLTransportDestroy(transport);
        return NULL;
    }
    return transport;
}

VLTransport *VLTransportCreatePooled(const void *uploadOptions, const void *downloadOptions,
                                     VLMuxPool *uploadPool, VLMuxPool *downloadPool,
                                     VLTransportMuxBuilder muxBuilder, void *muxContext,
                                     int *failure)
{
    VLTransport *transport;
    int result;

    if (failure != NULL)
        *failure = 0;
    transport = (VLTransport *)calloc(1, sizeof(*transport));
    if (transport == NULL) {
        VLMuxPoolRelease(uploadPool);
        VLMuxPoolRelease(downloadPool);
        return NULL;
    }
    if (uploadOptions == NULL) {
        VLTransportDestroy(transport);
        VLMuxPoolRelease(uploadPool);
        VLMuxPoolRelease(downloadPool);
        return NULL;
    }
    transport->upload = *(const VLTransportOptionsC *)uploadOptions;
    transport->download = downloadOptions != NULL
                              ? *(const VLTransportOptionsC *)downloadOptions
                              : transport->upload;
    transport->download.kind = transport->upload.kind;
    transport->download.mode = transport->upload.mode;
    transport->download.useHTTP11 = 0;
    transport->upload.useHTTP11 = 0;
    transport->splitFlag = downloadPool != NULL ? 1 : 0;
    transport->useMux = 1;
    transport->uploadPool = uploadPool;
    transport->downloadPool = downloadPool;
    transport->muxBuilder = muxBuilder;
    transport->muxContext = muxContext;
    vl_transport_normalize_path(&transport->upload);
    vl_transport_normalize_path(&transport->download);
    vl_transport_reset_http(transport);
    if (transport->upload.kind == 1)
        result = vl_setup_grpc(transport);
    else
        result = vl_setup_http(transport);
    if (result == 0) {
        if (failure != NULL)
            *failure = transport->muxFailed;
        transport->failed = 1;
        VLTransportDestroy(transport);
        return NULL;
    }
    return transport;
}

void VLTransportDestroy(VLTransport *transport)
{
    VLMuxClient *client;

    if (transport == NULL)
        return;
    while (transport->outputLength != 0 && transport->failed == 0 &&
           vl_transport_flush_output(transport) != 0)
        ;
    VLMuxClose(transport->muxStreamSplit);
    VLMuxClose(transport->muxStream);
    client = transport->uploadClient;
    if (client != transport->downloadClient)
        VLMuxClientRelease(client);
    VLMuxClientRelease(transport->downloadClient);
    VLMuxPoolRelease(transport->uploadPool);
    VLMuxPoolRelease(transport->downloadPool);
    OGCoreH2Destroy(transport->h2);
    OGCoreH2Destroy(transport->h2Split);
    if (transport->splitActive != 0) {
        if (transport->splitCallbacks.close != NULL)
            transport->splitCallbacks.close(transport->splitCallbacks.context);
        transport->splitActive = 0;
    }
    free(transport->output);
    free(transport->grpcData);
    free(transport->input.data);
    free(transport);
}
