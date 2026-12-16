#include "VLMux.h"

#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

#include "OGCoreSocket.h"

#define VL_MUX_POOL_SLOTS 32
#define VL_MUX_POOL_SIZE 0x8C
#define VL_MUX_CLIENT_SIZE 0xD0

struct VLMuxPool {
    char *name;
    VLMuxLimits limits;
    int maxConcurrency;
    int maxConnections;
    int refCount;
    int classic;
    uint64_t lastUsed;
    pthread_mutex_t mutex;
    VLMuxClient **clients;
    int clientCount;
    int clientCapacity;
};

struct VLMuxClient {
    VLMuxLimits limits;
    pthread_mutex_t mutex;
    pthread_cond_t cond;
    int state;
    OGCoreH2Callbacks callbacks;
    OGCoreH2 *h2;
    VLMuxStream **streams;
    int streamCount;
    int streamCapacity;
    int refCount;
    int activeCount;
    int inPool;
    int reuseRemaining;
    int requestRemaining;
    int64_t expiresAt;
    int64_t idleAt;
};

struct VLMuxStream {
    VLMuxClient *client;
    VLMuxStream *exchange;
    uint32_t streamId;
    int refCount;
    int fd0;
    int fd1;
    int notified;
    int child;
    int failed;
    int peerClosed;
    int closing;
};

static pthread_mutex_t vl_mux_pool_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t vl_mux_lock = PTHREAD_MUTEX_INITIALIZER;
static VLMuxPool *vl_mux_pools[VL_MUX_POOL_SLOTS];

static int64_t vl_mux_now_ms(void)
{
    struct timeval now;

    gettimeofday(&now, NULL);
    return (int64_t)now.tv_sec * 1000 + now.tv_usec / 1000;
}

static int vl_mux_random_between(int low, int high)
{
    if (high > low)
        low += (int)(arc4random() % (unsigned int)(high - low + 1));
    return low;
}

static void vl_mux_stream_release(VLMuxStream *stream)
{
    int remaining;

    if (stream == NULL)
        return;
    pthread_mutex_lock(&vl_mux_lock);
    remaining = stream->refCount - 1;
    stream->refCount = remaining;
    pthread_mutex_unlock(&vl_mux_lock);
    if (remaining == 0) {
        if (stream->fd0 >= 0)
            close(stream->fd0);
        if (stream->fd1 >= 0)
            close(stream->fd1);
        free(stream);
    }
}

static void vl_mux_notify_stream(VLMuxStream *stream)
{
    static const uint8_t wake = 1;

    if (stream == NULL)
        return;
    pthread_mutex_lock(&vl_mux_lock);
    stream->failed = 1;
    if (stream->notified == 0 && stream->closing == 0 && stream->fd1 >= 0) {
        if (OGCoreSocketSend(stream->fd1, &wake, 1) == 1)
            stream->notified = 1;
    }
    pthread_mutex_unlock(&vl_mux_lock);
}

static VLMuxStream *vl_mux_exchange_create(VLMuxClient *client, int pid, int createPair)
{
    VLMuxStream *stream;

    (void)pid;
    stream = (VLMuxStream *)calloc(1, sizeof(*stream));
    if (stream == NULL)
        return NULL;
    stream->client = client;
    stream->refCount = 1;
    stream->fd0 = -1;
    stream->fd1 = -1;
    if (createPair != 0) {
        int fds[2];
        struct timeval receiveTimeout = {10, 0};
        int flags;

        if (socketpair(AF_UNIX, SOCK_STREAM, 0, fds) != 0) {
            stream->fd0 = -1;
            stream->fd1 = -1;
            vl_mux_stream_release(stream);
            return NULL;
        }
        stream->fd0 = fds[0];
        stream->fd1 = fds[1];
        OGCoreSocketPrepare(stream->fd0);
        OGCoreSocketPrepare(stream->fd1);
        fcntl(stream->fd0, F_SETFD, FD_CLOEXEC);
        fcntl(stream->fd1, F_SETFD, FD_CLOEXEC);
        flags = fcntl(stream->fd1, F_GETFL, 0);
        if (flags >= 0)
            fcntl(stream->fd1, F_SETFL, flags | O_NONBLOCK);
        setsockopt(stream->fd0, SOL_SOCKET, SO_RCVTIMEO, &receiveTimeout,
                   sizeof(receiveTimeout));
    }
    return stream;
}

static void vl_mux_remove_stream_at(VLMuxClient *client, int index)
{
    int i;

    for (i = index; i + 1 < client->streamCount; ++i)
        client->streams[i] = client->streams[i + 1];
    client->streamCount -= 1;
    if (client->streamCount == 0)
        client->idleAt = vl_mux_now_ms();
}

static void vl_mux_destroy_client(VLMuxClient *client)
{
    int remaining;

    if (client == NULL)
        return;
    pthread_mutex_lock(&client->mutex);
    remaining = client->refCount - 1;
    client->refCount = remaining;
    pthread_mutex_unlock(&client->mutex);
    if (remaining == 0) {
        OGCoreH2Destroy(client->h2);
        if (client->callbacks.close != NULL)
            client->callbacks.close(client->callbacks.context);
        free(client->streams);
        pthread_cond_destroy(&client->cond);
        pthread_mutex_destroy(&client->mutex);
        free(client);
    }
}

static void vl_mux_client_fail(VLMuxClient *client)
{
    int i;

    client->state = 2;
    for (i = client->streamCount - 1; i >= 0; --i) {
        VLMuxStream *stream = client->streams[i];

        if (stream->exchange != NULL)
            vl_mux_notify_stream(stream->exchange);
        if (stream->child != 0) {
            vl_mux_remove_stream_at(client, i);
            vl_mux_stream_release(stream->exchange);
            vl_mux_stream_release(stream);
        } else {
            pthread_mutex_lock(&vl_mux_lock);
            stream->failed = 1;
            if (stream->notified == 0 && stream->closing == 0 && stream->fd1 >= 0) {
                static const uint8_t wake = 1;
                if (OGCoreSocketSend(stream->fd1, &wake, 1) == 1)
                    stream->notified = 1;
            }
            pthread_mutex_unlock(&vl_mux_lock);
        }
    }
    pthread_cond_broadcast(&client->cond);
}

static void vl_mux_observer(void *context, uint32_t streamId, int event)
{
    VLMuxClient *client = (VLMuxClient *)context;
    VLMuxStream *stream = NULL;
    int i;

    for (i = 0; i < client->streamCount; ++i) {
        if (client->streams[i]->streamId == streamId) {
            stream = client->streams[i];
            break;
        }
    }
    if (stream == NULL)
        return;
    if (event != 0) {
        if (event == 2 && stream->exchange != NULL)
            vl_mux_notify_stream(stream->exchange);
        if (stream->child != 0) {
            int index = i;
            vl_mux_remove_stream_at(client, index);
            vl_mux_stream_release(stream->exchange);
            vl_mux_stream_release(stream);
            return;
        }
        if (event != 2)
            return;
        pthread_mutex_lock(&vl_mux_lock);
        stream->failed = 1;
    } else {
        if (stream->child != 0)
            return;
        pthread_mutex_lock(&vl_mux_lock);
    }
    if (stream->notified == 0 && stream->closing == 0 && stream->fd1 >= 0) {
        static const uint8_t wake = 1;
        if (OGCoreSocketSend(stream->fd1, &wake, 1) == 1)
            stream->notified = 1;
    }
    pthread_mutex_unlock(&vl_mux_lock);
}

static int vl_mux_stream_send(VLMuxClient *client, uint32_t streamId,
                              const void *data, size_t length, int endStream)
{
    struct timeval now;
    struct timespec deadline;
    size_t sent = 0;
    int endSent = 0;

    gettimeofday(&now, NULL);
    deadline.tv_sec = now.tv_sec + 30;
    deadline.tv_nsec = 1000 * now.tv_usec;
    for (;;) {
        int64_t window;
        size_t chunk;
        int endChunk;
        int result;

        if (sent == length) {
            if (endStream == 0 || endSent != 0)
                return 1;
            if (client->state != 1)
                return 0;
            if (OGCoreH2SendWindow(client->h2, streamId) < 0)
                return 0;
            endChunk = OGCoreH2Send(client->h2, streamId, NULL, 0, 1);
            return endChunk != 0;
        }
        if (client->state != 1)
            return 0;
        window = OGCoreH2SendWindow(client->h2, streamId);
        if (window < 0)
            return 0;
        if (window == 0) {
            int waitResult = pthread_cond_timedwait(&client->cond, &client->mutex,
                                                    &deadline);
            if (waitResult == ETIMEDOUT)
                return 0;
            continue;
        }
        chunk = (size_t)window;
        if (chunk > length - sent)
            chunk = length - sent;
        endChunk = endStream != 0 && sent + chunk == length;
        result = OGCoreH2Send(client->h2, streamId,
                              (const uint8_t *)data + sent, chunk, endChunk);
        if (result != 0) {
            sent += chunk;
            if (endChunk != 0)
                endSent = 1;
            continue;
        }
        gettimeofday(&now, NULL);
        deadline.tv_sec = now.tv_sec + 30;
        deadline.tv_nsec = 1000 * now.tv_usec;
        if (pthread_cond_timedwait(&client->cond, &client->mutex, &deadline) ==
            ETIMEDOUT)
            return 0;
    }
}

static int vl_mux_stream_request(VLMuxClient *client, VLMuxStream *stream,
                                 VLMuxStream *exchange, const char *const *headers,
                                 int headerCount, int endStream)
{
    struct timeval now;
    struct timespec deadline;
    int count;
    int capacity;
    int streamId;

    if (client->h2 == NULL)
        return -1;
    count = client->streamCount;
    if (count == client->streamCapacity) {
        capacity = count != 0 ? count * 2 : 16;
        void *grown = realloc(client->streams, sizeof(VLMuxStream *) * (size_t)capacity);
        if (grown == NULL)
            return -1;
        client->streams = (VLMuxStream **)grown;
        client->streamCapacity = capacity;
    }
    gettimeofday(&now, NULL);
    deadline.tv_sec = now.tv_sec + 30;
    deadline.tv_nsec = 1000 * now.tv_usec;
    for (;;) {
        if (client->state != 1)
            return -1;
        if (OGCoreH2CanOpen(client->h2) != 0 || OGCoreH2Failed(client->h2) != 0) {
            if (client->state != 1 || OGCoreH2CanOpen(client->h2) == 0)
                return -1;
            streamId = OGCoreH2Request(client->h2, headers, (uint32_t)headerCount,
                                       endStream, exchange != NULL ? 1 : 0);
            stream->streamId = (uint32_t)streamId;
            if (streamId <= 0) {
                if (OGCoreH2Failed(client->h2) != 0)
                    vl_mux_client_fail(client);
                return -1;
            }
            if (exchange != NULL) {
                pthread_mutex_lock(&vl_mux_lock);
                exchange->refCount += 1;
                pthread_mutex_unlock(&vl_mux_lock);
                stream->exchange = exchange;
            }
            client->streams[client->streamCount] = stream;
            client->streamCount += 1;
            return streamId;
        }
        if (pthread_cond_timedwait(&client->cond, &client->mutex, &deadline) ==
            ETIMEDOUT)
            return -1;
    }
}

int VLMuxSend(VLMuxStream *stream, const void *data, size_t length, int endStream)
{
    VLMuxClient *client;
    VLMuxStream *exchange;
    int peerClosed;
    int result = 0;
    int i;
    int found = 0;

    if (stream == NULL)
        return 0;
    client = stream->client;
    pthread_mutex_lock(&vl_mux_lock);
    if (stream->failed != 0) {
        pthread_mutex_unlock(&vl_mux_lock);
        return 0;
    }
    peerClosed = stream->peerClosed;
    pthread_mutex_unlock(&vl_mux_lock);
    result = 0;
    if (peerClosed != 0)
        return 0;
    exchange = stream->exchange;
    if (exchange != NULL) {
        pthread_mutex_lock(&vl_mux_lock);
        if (exchange->failed != 0) {
            pthread_mutex_unlock(&vl_mux_lock);
            return 0;
        }
        peerClosed = exchange->peerClosed;
        pthread_mutex_unlock(&vl_mux_lock);
        if (peerClosed != 0)
            return 0;
    }
    pthread_mutex_lock(&client->mutex);
    for (i = 0; i < client->streamCount; ++i) {
        if (client->streams[i]->streamId == stream->streamId) {
            found = 1;
            result = vl_mux_stream_send(client, stream->streamId, data, length,
                                        endStream);
            break;
        }
    }
    if (result != 0) {
        result = 1;
    } else if (client->h2 != NULL && OGCoreH2Failed(client->h2) != 0) {
        vl_mux_client_fail(client);
    } else if (found == 0) {
        result = 0;
    }
    pthread_mutex_unlock(&client->mutex);
    return result;
}

int VLMuxReceive(VLMuxStream *stream, void *buffer, size_t capacity)
{
    VLMuxClient *client;
    int repeat = 0;

    if (stream == NULL)
        return -1;
    client = stream->client;
    pthread_mutex_lock(&vl_mux_lock);
    if (stream->failed != 0) {
        pthread_mutex_unlock(&vl_mux_lock);
        return -1;
    }
    for (;;) {
        int previous = repeat;
        int peerClosed;
        int result;

        peerClosed = stream->peerClosed;
        pthread_mutex_unlock(&vl_mux_lock);
        if (peerClosed != 0)
            return -1;
        pthread_mutex_lock(&client->mutex);
        if (client->state == 2) {
            pthread_mutex_unlock(&client->mutex);
            return -1;
        }
        result = OGCoreH2Receive(client->h2, stream->streamId, buffer, capacity);
        if (result == -2) {
            pthread_mutex_lock(&vl_mux_lock);
            if (stream->notified != 0 && stream->failed == 0) {
                uint8_t byte;
                if (recv(stream->fd0, &byte, 1, MSG_DONTWAIT) != 0)
                    stream->notified = 0;
                else
                    stream->peerClosed = 1;
            }
            pthread_mutex_unlock(&vl_mux_lock);
        } else if (result >= 1) {
            if (OGCoreH2Buffered(client->h2, stream->streamId) == 0) {
                pthread_mutex_lock(&vl_mux_lock);
                if (stream->notified != 0 && stream->failed == 0) {
                    uint8_t byte;
                    if (recv(stream->fd0, &byte, 1, MSG_DONTWAIT) != 0)
                        stream->notified = 0;
                    else
                        stream->peerClosed = 1;
                }
                pthread_mutex_unlock(&vl_mux_lock);
            }
        }
        if (result == -1 && client->state == 1 && OGCoreH2Failed(client->h2) != 0) {
            vl_mux_client_fail(client);
            pthread_mutex_unlock(&client->mutex);
            if (result != -2)
                return -1;
        } else {
            pthread_mutex_unlock(&client->mutex);
            if (result != -2)
                return result;
        }
        pthread_mutex_lock(&vl_mux_lock);
        if (stream->failed != 0) {
            pthread_mutex_unlock(&vl_mux_lock);
            return -1;
        }
        peerClosed = stream->peerClosed;
        pthread_mutex_unlock(&vl_mux_lock);
        if (peerClosed != 0)
            return -1;
        if (previous != 0)
            return -2;
        {
            uint8_t byte;
            ssize_t count = recv(stream->fd0, &byte, 1, MSG_PEEK);
            if (count == 0)
                return -1;
            if (count < 0 && errno != EINTR)
                return -1;
        }
        pthread_mutex_lock(&vl_mux_lock);
        repeat = 1;
        if (stream->failed != 0) {
            pthread_mutex_unlock(&vl_mux_lock);
            return -1;
        }
    }
}

int VLMuxStatus(VLMuxStream *stream)
{
    VLMuxClient *client;
    int status = 0;

    if (stream == NULL)
        return 0;
    client = stream->client;
    pthread_mutex_lock(&client->mutex);
    if (client->h2 != NULL)
        status = OGCoreH2Status(client->h2, stream->streamId);
    pthread_mutex_unlock(&client->mutex);
    return status;
}

int VLMuxGRPCStatus(VLMuxStream *stream)
{
    VLMuxClient *client;
    int status = -1;

    if (stream == NULL)
        return -1;
    client = stream->client;
    pthread_mutex_lock(&client->mutex);
    if (client->h2 != NULL)
        status = OGCoreH2GRPCStatus(client->h2, stream->streamId);
    pthread_mutex_unlock(&client->mutex);
    return status;
}

int VLMuxDescriptor(VLMuxStream *stream)
{
    return stream != NULL && stream->fd0 >= 0 ? stream->fd0 : -1;
}

void VLMuxClose(VLMuxStream *stream)
{
    VLMuxClient *client;
    int i;
    int index = -1;

    if (stream == NULL)
        return;
    client = stream->client;
    pthread_mutex_lock(&client->mutex);
    for (i = 0; i < client->streamCount; ++i) {
        if (client->streams[i]->streamId == stream->streamId) {
            index = i;
            break;
        }
    }
    if (index >= 0 && client->streams[index] == stream) {
        if (client->h2 != NULL && client->state == 1)
            OGCoreH2Close(client->h2, stream->streamId);
        vl_mux_remove_stream_at(client, index);
        if (stream->exchange != NULL) {
            VLMuxStream *exchange = stream->exchange;
            int remaining;

            pthread_mutex_lock(&vl_mux_lock);
            remaining = exchange->refCount - 1;
            exchange->refCount = remaining;
            pthread_mutex_unlock(&vl_mux_lock);
            if (remaining == 0) {
                if (exchange->fd0 >= 0)
                    close(exchange->fd0);
                if (exchange->fd1 >= 0)
                    close(exchange->fd1);
                free(exchange);
            }
            stream->exchange = NULL;
        }
    }
    pthread_mutex_unlock(&client->mutex);
    pthread_mutex_lock(&vl_mux_lock);
    stream->closing = 1;
    pthread_mutex_unlock(&vl_mux_lock);
    vl_mux_stream_release(stream);
}

VLMuxStream *VLMuxOpen(VLMuxClient *client, VLMuxStream *exchange,
                       const char *const *headers, int headerCount, int endStream)
{
    VLMuxStream *stream;
    int result;

    if (client == NULL)
        return NULL;
    stream = vl_mux_exchange_create(client, 0, exchange == NULL ? 1 : 0);
    if (stream == NULL)
        return NULL;
    pthread_mutex_lock(&client->mutex);
    result = vl_mux_stream_request(client, stream, exchange, headers, headerCount,
                                   endStream);
    pthread_mutex_unlock(&client->mutex);
    if (result <= 0) {
        vl_mux_stream_release(stream);
        return NULL;
    }
    return stream;
}

int VLMuxPost(VLMuxClient *client, VLMuxStream *parent,
              const char *const *headers, int headerCount,
              const void *data, size_t dataLength)
{
    VLMuxStream *stream;
    int result;
    int success = 0;

    if (client == NULL)
        return 0;
    stream = (VLMuxStream *)calloc(1, sizeof(*stream));
    if (stream == NULL)
        return 0;
    stream->client = client;
    stream->child = 1;
    stream->refCount = 1;
    stream->fd0 = -1;
    stream->fd1 = -1;
    pthread_mutex_lock(&client->mutex);
    result = vl_mux_stream_request(client, stream, parent, headers, headerCount,
                                   dataLength == 0 ? 1 : 0);
    if (result <= 0) {
        pthread_mutex_unlock(&client->mutex);
        pthread_mutex_lock(&vl_mux_lock);
        if (stream->refCount > 1) {
            stream->refCount -= 1;
            pthread_mutex_unlock(&vl_mux_lock);
        } else {
            pthread_mutex_unlock(&vl_mux_lock);
            if (stream->fd0 >= 0)
                close(stream->fd0);
            if (stream->fd1 >= 0)
                close(stream->fd1);
            free(stream);
        }
        return 0;
    }
    if (dataLength != 0) {
        if (vl_mux_stream_send(client, (uint32_t)result, data, dataLength, 1) == 0) {
            int i;

            for (i = 0; i < client->streamCount; ++i) {
                if (client->streams[i] == stream) {
                    OGCoreH2Close(client->h2, stream->streamId);
                    vl_mux_remove_stream_at(client, i);
                    break;
                }
            }
            vl_mux_stream_release(stream->exchange);
            vl_mux_stream_release(stream);
            if (OGCoreH2Failed(client->h2) != 0)
                vl_mux_client_fail(client);
            pthread_mutex_unlock(&client->mutex);
            return 0;
        }
    }
    pthread_mutex_unlock(&client->mutex);
    pthread_mutex_lock(&vl_mux_lock);
    if (parent != NULL)
        success = parent->failed == 0 && parent->peerClosed == 0;
    else
        success = 1;
    pthread_mutex_unlock(&vl_mux_lock);
    return success;
}

static int vl_mux_thread(void *argument);

static void *vl_mux_thread_entry(void *argument)
{
    (void)vl_mux_thread(argument);
    return NULL;
}

static int vl_mux_thread(void *argument)
{
    VLMuxClient *client = (VLMuxClient *)argument;
    uint8_t *buffer = (uint8_t *)malloc(0x4000);
    int descriptor = -1;

    if (client->callbacks.descriptor != NULL)
        descriptor = client->callbacks.descriptor(client->callbacks.context);
    if (buffer == NULL)
        goto cleanup;
    for (;;) {
        struct pollfd polled;
        int ready = 1;
        int shouldRead = 0;

        polled.fd = descriptor;
        polled.events = POLLIN;
        polled.revents = 0;
        if (client->callbacks.pending == NULL ||
            client->callbacks.pending(client->callbacks.context) == 0) {
            ready = poll(&polled, 1, 2000);
            if (ready <= -1 && errno != EINTR)
                goto cleanup;
        }
        pthread_mutex_lock(&client->mutex);
        shouldRead = 0;
        if (client->state != 1)
            goto unlock_check;
        {
            int64_t pingAge = OGCoreH2PingAgeMillis(client->h2);
            int condition = 0;

            if (client->limits.keepAlivePeriod >= 1) {
                if (pingAge >= 0) {
                    int64_t timeout = client->limits.keepAliveTimeout >= 1
                                          ? 1000LL * client->limits.keepAliveTimeout
                                          : 15000LL;
                    condition = pingAge < timeout;
                } else {
                    if (client->limits.permitWithoutStream == 0 &&
                        client->streamCount == 0) {
                        goto idle_check;
                    }
                    if (OGCoreH2IdleMillis(client->h2) <
                        1000LL * client->limits.keepAlivePeriod) {
                        goto idle_check;
                    }
                    condition = OGCoreH2SendPing(client->h2);
                }
                if (condition == 0)
                    goto unlock_check;
            }
            shouldRead = 1;
            if (client->activeCount == 0) {
idle_check:
                shouldRead = 1;
                if (client->activeCount == 0) {
                    int64_t idle = vl_mux_now_ms() - client->idleAt;
                    shouldRead = idle < 90000;
                    if ((idle >> 32) != 0)
                        shouldRead = idle < 0;
                }
            }
        }
unlock_check:
        pthread_mutex_unlock(&client->mutex);
        if (ready >= 1 && shouldRead != 0) {
            int received = client->callbacks.read(client->callbacks.context, buffer,
                                                  0x4000);
            if (received != -2) {
                if (received < 1)
                    goto cleanup;
                pthread_mutex_lock(&client->mutex);
                shouldRead = 0;
                if (client->state == 1)
                    shouldRead = OGCoreH2Feed(client->h2, buffer,
                                              (size_t)received) != 0;
                pthread_cond_broadcast(&client->cond);
                pthread_mutex_unlock(&client->mutex);
            }
        }
        if (shouldRead == 0)
            goto cleanup;
    }
cleanup:
    pthread_mutex_lock(&client->mutex);
    vl_mux_client_fail(client);
    pthread_mutex_unlock(&client->mutex);
    free(buffer);
    vl_mux_destroy_client(client);
    return 0;
}

int VLMuxClientAttach(VLMuxClient *client, const OGCoreH2Callbacks *callbacks)
{
    pthread_t thread;
    int result;

    if (client == NULL || callbacks == NULL)
        return 0;
    pthread_mutex_lock(&client->mutex);
    client->callbacks = *callbacks;
    client->h2 = OGCoreH2CreateWithWindow(callbacks, 0,
                                          client->limits.initialWindow);
    if (client->h2 != NULL) {
        OGCoreH2Observe(client->h2, vl_mux_observer, client);
        client->refCount += 1;
        client->state = 1;
        client->idleAt = vl_mux_now_ms();
        if (pthread_create(&thread, NULL, vl_mux_thread_entry, client) == 0) {
            pthread_detach(thread);
            result = 1;
            goto done;
        }
        client->refCount -= 1;
    }
    client->state = 2;
    result = 0;
done:
    pthread_cond_broadcast(&client->cond);
    pthread_mutex_unlock(&client->mutex);
    return result;
}

int VLMuxClientAbandon(VLMuxClient *client)
{
    if (client == NULL)
        return -1;
    pthread_mutex_lock(&client->mutex);
    client->state = 2;
    pthread_cond_broadcast(&client->cond);
    return pthread_mutex_unlock(&client->mutex);
}

int VLMuxClientAwait(VLMuxClient *client)
{
    struct timeval now;
    struct timespec deadline;
    int state;

    if (client == NULL)
        return 0;
    gettimeofday(&now, NULL);
    deadline.tv_sec = now.tv_sec + 20;
    deadline.tv_nsec = 1000 * now.tv_usec;
    pthread_mutex_lock(&client->mutex);
    for (;;) {
        state = client->state;
        if (state != 0)
            break;
        if (pthread_cond_timedwait(&client->cond, &client->mutex, &deadline) ==
            ETIMEDOUT) {
            state = client->state;
            break;
        }
    }
    pthread_mutex_unlock(&client->mutex);
    return state == 1 ? 1 : 0;
}

int VLMuxClientRelease(VLMuxClient *client)
{
    if (client == NULL)
        return 0;
    pthread_mutex_lock(&client->mutex);
    client->activeCount -= 1;
    if (client->activeCount == 0 && client->streamCount == 0)
        client->idleAt = vl_mux_now_ms();
    if (client->inPool != 0 || client->activeCount != 0 || client->streamCount != 0 ||
        client->state != 1 || client->callbacks.descriptor == NULL) {
        pthread_mutex_unlock(&client->mutex);
    } else {
        int descriptor = client->callbacks.descriptor(client->callbacks.context);
        pthread_mutex_unlock(&client->mutex);
        if (descriptor >= 0)
            shutdown(descriptor, SHUT_RDWR);
    }
    vl_mux_destroy_client(client);
    return 1;
}

int VLMuxClientSpend(VLMuxClient *client)
{
    int remaining;
    int result = 0;

    if (client == NULL)
        return 0;
    pthread_mutex_lock(&client->mutex);
    remaining = client->requestRemaining - 1;
    client->requestRemaining = remaining;
    if (remaining >= 1) {
        if (client->expiresAt == 0 || vl_mux_now_ms() <= client->expiresAt)
            result = client->state == 1 ? 1 : 0;
    }
    pthread_mutex_unlock(&client->mutex);
    return result;
}

VLMuxLimits *VLMuxDefaultLimits(VLMuxLimits *limits)
{
    memset(limits, 0, sizeof(*limits));
    limits->maxConnectionsLow = 3;
    limits->maxConnectionsHigh = 3;
    limits->maxRequestsLow = 600;
    limits->maxRequestsHigh = 900;
    limits->maxReusableLow = 1800;
    limits->maxReusableHigh = 3000;
    limits->keepAlivePeriod = 45;
    limits->keepAliveTimeout = 15;
    limits->permitWithoutStream = 1;
    return limits;
}

static int vl_mux_pool_is_lru(VLMuxPool *candidate, VLMuxPool *oldest)
{
    return candidate->lastUsed < oldest->lastUsed;
}

VLMuxPool *VLMuxPoolShared(const char *name, const VLMuxLimits *limits)
{
    VLMuxPool *found = NULL;
    int emptyIndex = -1;
    int oldestIndex = -1;
    int i;

    if (name == NULL || limits == NULL)
        return NULL;
    pthread_mutex_lock(&vl_mux_pool_lock);
    for (i = 0; i < VL_MUX_POOL_SLOTS; ++i) {
        VLMuxPool *pool = vl_mux_pools[i];

        if (pool != NULL) {
            if (strcmp(pool->name, name) == 0) {
                found = pool;
                break;
            }
            if (oldestIndex < 0 ||
                vl_mux_pool_is_lru(pool, vl_mux_pools[oldestIndex]))
                oldestIndex = i;
        } else if (emptyIndex < 0) {
            emptyIndex = i;
        }
    }
    if (found == NULL && emptyIndex < 0 && oldestIndex >= 0) {
        VLMuxPool *pool = vl_mux_pools[oldestIndex];
        int references;
        int clients;

        pthread_mutex_lock(&pool->mutex);
        references = pool->refCount;
        clients = pool->clientCount;
        pthread_mutex_unlock(&pool->mutex);
        if (references + clients == 0) {
            pthread_mutex_destroy(&pool->mutex);
            free(pool->clients);
            free(pool->name);
            free(pool);
            vl_mux_pools[oldestIndex] = NULL;
            emptyIndex = oldestIndex;
        }
    }
    if (found == NULL && emptyIndex >= 0) {
        VLMuxPool *pool = (VLMuxPool *)calloc(1, sizeof(*pool));

        if (pool != NULL) {
            pool->name = strdup(name);
            pool->limits = *limits;
            pool->maxConcurrency = vl_mux_random_between(limits->maxConcurrencyLow,
                                                          limits->maxConcurrencyHigh);
            pool->maxConnections = vl_mux_random_between(limits->maxConnectionsLow,
                                                          limits->maxConnectionsHigh);
            if (pool->name == NULL) {
                free(pool);
                pool = NULL;
            } else if (pthread_mutex_init(&pool->mutex, NULL) != 0) {
                free(pool->name);
                free(pool);
                pool = NULL;
            } else {
                vl_mux_pools[emptyIndex] = pool;
                found = pool;
            }
        }
    }
    if (found != NULL) {
        found->lastUsed = vl_mux_now_ms();
        found->refCount += 1;
    }
    pthread_mutex_unlock(&vl_mux_pool_lock);
    return found;
}

int VLMuxPoolRelease(VLMuxPool *pool)
{
    if (pool == NULL)
        return 0;
    pthread_mutex_lock(&vl_mux_pool_lock);
    pool->refCount -= 1;
    return pthread_mutex_unlock(&vl_mux_pool_lock);
}

int VLMuxPoolClassic(VLMuxPool *pool)
{
    int classic;

    if (pool == NULL)
        return 0;
    pthread_mutex_lock(&pool->mutex);
    classic = pool->classic;
    pthread_mutex_unlock(&pool->mutex);
    return classic;
}

int VLMuxPoolSetClassic(VLMuxPool *pool)
{
    if (pool == NULL)
        return -1;
    pthread_mutex_lock(&pool->mutex);
    pool->classic = 1;
    return pthread_mutex_unlock(&pool->mutex);
}

static VLMuxClient *vl_mux_pool_new_client(VLMuxPool *pool, int *isNew)
{
    VLMuxClient *client;
    int now;

    client = (VLMuxClient *)calloc(1, sizeof(*client));
    if (client == NULL)
        return NULL;
    if (pool->clientCount == pool->clientCapacity) {
        int capacity = pool->clientCount != 0 ? pool->clientCount * 2 : 4;
        void *grown = realloc(pool->clients, sizeof(VLMuxClient *) * (size_t)capacity);

        if (grown == NULL) {
            free(client);
            return NULL;
        }
        pool->clients = (VLMuxClient **)grown;
        pool->clientCapacity = capacity;
    }
    if (pthread_mutex_init(&client->mutex, NULL) != 0) {
        free(client);
        return NULL;
    }
    if (pthread_cond_init(&client->cond, NULL) != 0) {
        pthread_mutex_destroy(&client->mutex);
        free(client);
        return NULL;
    }
    client->limits = pool->limits;
    client->refCount = 1;
    client->activeCount = 0;
    client->inPool = 1;
    client->reuseRemaining = -1;
    client->requestRemaining = 0x7FFFFFFF;
    client->idleAt = vl_mux_now_ms();
    now = vl_mux_random_between(pool->limits.maxReuseLow, pool->limits.maxReuseHigh);
    if (now >= 1)
        client->reuseRemaining = now - 1;
    now = vl_mux_random_between(pool->limits.maxRequestsLow,
                                pool->limits.maxRequestsHigh);
    if (now >= 1)
        client->requestRemaining = now;
    now = vl_mux_random_between(pool->limits.maxReusableLow,
                                pool->limits.maxReusableHigh);
    if (now >= 1)
        client->expiresAt = vl_mux_now_ms() + 1000LL * now;
    pool->clients[pool->clientCount] = client;
    pool->clientCount += 1;
    *isNew = 1;
    return client;
}

VLMuxClient *VLMuxPoolAcquire(VLMuxPool *pool, int *isNew)
{
    VLMuxClient *chosen = NULL;
    VLMuxClient **candidates = NULL;
    int candidateCount = 0;
    int index;
    int count;

    if (pool == NULL || isNew == NULL)
        return NULL;
    *isNew = 0;
    pthread_mutex_lock(&pool->mutex);
    if (pool->clientCount == 0)
        goto create;
    index = 0;
    while (index < pool->clientCount) {
        VLMuxClient *client = pool->clients[index];
        int state;
        int usable;

        pthread_mutex_lock(&client->mutex);
        state = client->state;
        usable = state != 2 && client->reuseRemaining != 0 &&
                 client->requestRemaining >= 1;
        if (usable && client->expiresAt != 0 &&
            vl_mux_now_ms() > client->expiresAt)
            usable = 0;
        if (!usable) {
            pthread_mutex_unlock(&client->mutex);
            for (count = index; count + 1 < pool->clientCount; ++count)
                pool->clients[count] = pool->clients[count + 1];
            pool->clientCount -= 1;
            pthread_mutex_lock(&client->mutex);
            client->inPool = 0;
            if (client->activeCount == 0 && client->streamCount == 0 &&
                state == 1 && client->callbacks.descriptor != NULL) {
                int descriptor = client->callbacks.descriptor(client->callbacks.context);
                pthread_mutex_unlock(&client->mutex);
                if (descriptor >= 0)
                    shutdown(descriptor, SHUT_RDWR);
            } else {
                pthread_mutex_unlock(&client->mutex);
            }
            vl_mux_destroy_client(client);
            if (index >= pool->clientCount)
                break;
            continue;
        }
        if (state == 0) {
            pthread_mutex_unlock(&client->mutex);
            index += 1;
            continue;
        }
        {
            int canOpen = OGCoreH2CanOpen(client->h2);
            pthread_mutex_unlock(&client->mutex);
            if (canOpen != 0) {
                index += 1;
                continue;
            }
            for (count = index; count + 1 < pool->clientCount; ++count)
                pool->clients[count] = pool->clients[count + 1];
            pool->clientCount -= 1;
            pthread_mutex_lock(&client->mutex);
            client->inPool = 0;
            if (client->activeCount == 0 && client->streamCount == 0 &&
                state == 1 && client->callbacks.descriptor != NULL) {
                int descriptor = client->callbacks.descriptor(client->callbacks.context);
                pthread_mutex_unlock(&client->mutex);
                if (descriptor >= 0)
                    shutdown(descriptor, SHUT_RDWR);
            } else {
                pthread_mutex_unlock(&client->mutex);
            }
            vl_mux_destroy_client(client);
            if (index >= pool->clientCount)
                break;
            continue;
        }
    }
    count = pool->clientCount;
    if (count == 0)
        goto create;
    candidates = (VLMuxClient **)malloc(sizeof(VLMuxClient *) * (size_t)count);
    if (candidates == NULL)
        goto create;
    if ((pool->maxConnections >= 1 && count < pool->maxConnections))
        goto create;
    for (index = 0; index < count; ++index) {
        VLMuxClient *client = pool->clients[index];
        int active;

        pthread_mutex_lock(&client->mutex);
        active = client->activeCount;
        pthread_mutex_unlock(&client->mutex);
        if (pool->maxConcurrency < 1 || active < pool->maxConcurrency)
            candidates[candidateCount++] = client;
    }
    if (candidateCount == 0)
        goto create;
    chosen = candidates[arc4random_uniform((uint32_t)candidateCount)];
    free(candidates);
    candidates = NULL;
    if (chosen == NULL)
        goto create;
    goto acquired;

create:
    free(candidates);
    candidates = NULL;
    chosen = vl_mux_pool_new_client(pool, isNew);
    if (chosen == NULL) {
        pthread_mutex_unlock(&pool->mutex);
        return NULL;
    }
    if (*isNew != 0)
        goto acquired;
acquired:
    pthread_mutex_lock(&chosen->mutex);
    if (*isNew == 0 && chosen->reuseRemaining >= 1)
        chosen->reuseRemaining -= 1;
    chosen->activeCount += 1;
    chosen->refCount += 1;
    pthread_mutex_unlock(&chosen->mutex);
    pthread_mutex_unlock(&pool->mutex);
    return chosen;
}
