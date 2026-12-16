#include "OGMASQUEClient.h"

#include "OGCoreH2.h"
#include "OGCoreQPACK.h"
#include "OGCoreQUIC.h"
#include "OGCoreSocket.h"
#include "OGCoreTLS.h"

#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <mach/mach_time.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <openssl/ec.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/obj_mac.h>
#include <openssl/x509.h>
#include <poll.h>
#include <pthread.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

int OGCoreSocketResolve(const char *host, uint16_t port, double timeout,
                        void *addresses, int maximum, int *status);
int OGCoreSocketPreferredFamily(const char *host);
int OGCoreSocketOrderAddresses(void *addresses, int count, int family);
int OGCoreSocketConnect(const char *host, uint16_t port, double timeout,
                        int *failure, int *elapsed);

#define OG_MASQUE_ADDRESS_RECORD_SIZE 132
#define OG_MASQUE_ADDRESS_LIMIT 16
#define OG_MASQUE_MAX_QUEUE 512
#define OG_MASQUE_MAX_CAPSULE 65536
#define OG_MASQUE_MAX_DATAGRAM 2048
#define OG_MASQUE_MAX_INCOMING 16
#define OG_MASQUE_FAILURE_TEXT 192
#define OG_MASQUE_SETTINGS_DATAGRAM 0x33
#define OG_MASQUE_SETTINGS_DATAGRAM_OPT 0x276

typedef struct OGMASQUEPacket OGMASQUEPacket;
typedef struct OGMASQUEIncoming OGMASQUEIncoming;

struct OGMASQUEPacket {
    OGMASQUEPacket *next;
    uint32_t length;
    uint8_t bytes[];
};

struct OGMASQUEIncoming {
    uint64_t stream;
    int typeKnown;
    uint64_t type;
    int closed;
    OGQUICBuffer buffer;
};

struct OGMASQUEClient {
    int transport;
    void (*onPacket)(void *context, const void *bytes, size_t length);
    void *context;
    pthread_mutex_t lock;
    int pipeRead;
    int pipeWrite;
    int tcpFd;
    int udpFd;
    int connected;
    int closed;
    char failure[OG_MASQUE_FAILURE_TEXT];
    int failureCode;
    OGMASQUEPacket *queueHead;
    OGMASQUEPacket *queueTail;
    uint32_t queueCount;
    uint32_t packetLimit;
    OGQUICConnection *quic;
    uint64_t h3ControlStream;
    uint64_t h3RequestStream;
    uint64_t h3QuarterStreamId;
    int h3SettingsReceived;
    int h3DatagramSupported;
    int h3ResponseStatus;
    OGQUICBuffer h3ResponseBuffer;
    OGMASQUEIncoming h3Incoming[OG_MASQUE_MAX_INCOMING];
    uint32_t h3IncomingCount;
    OGCoreTLS *tls;
    OGCoreH2 *h2;
    int h2Stream;
    OGQUICBuffer h2CapsuleBuffer;
    pthread_t thread;
    int threadStarted;
};

static mach_timebase_info_data_t masque_timebase;
static pthread_once_t masque_timebaseOnce = PTHREAD_ONCE_INIT;

static void masque_init_timebase(void)
{
    mach_timebase_info(&masque_timebase);
}

static uint64_t masque_now_ms(void)
{
    pthread_once(&masque_timebaseOnce, masque_init_timebase);
    return (uint64_t)mach_absolute_time() * masque_timebase.numer /
           masque_timebase.denom / 1000000ULL;
}

static size_t masque_varint_length(uint64_t value)
{
    if (value < 0x40) return 1;
    if (value < 0x4000) return 2;
    if (value < 0x40000000ULL) return 4;
    return 8;
}

static size_t masque_varint_encode(uint8_t *out, uint64_t value)
{
    if (value < 0x40) {
        out[0] = (uint8_t)value;
        return 1;
    }
    if (value < 0x4000) {
        out[0] = (uint8_t)(0x40 | (value >> 8));
        out[1] = (uint8_t)value;
        return 2;
    }
    if (value < 0x40000000ULL) {
        out[0] = (uint8_t)(0x80 | (value >> 24));
        out[1] = (uint8_t)(value >> 16);
        out[2] = (uint8_t)(value >> 8);
        out[3] = (uint8_t)value;
        return 4;
    }
    out[0] = (uint8_t)(0xC0 | (value >> 56));
    out[1] = (uint8_t)(value >> 48);
    out[2] = (uint8_t)(value >> 40);
    out[3] = (uint8_t)(value >> 32);
    out[4] = (uint8_t)(value >> 24);
    out[5] = (uint8_t)(value >> 16);
    out[6] = (uint8_t)(value >> 8);
    out[7] = (uint8_t)value;
    return 8;
}

static int masque_varint_decode(const uint8_t *data, size_t length,
                                size_t *position, uint64_t *value)
{
    if (*position >= length) return 0;
    uint8_t first = data[*position];
    size_t count = (size_t)1 << (first >> 6);
    if (count > length - *position) return 0;
    uint64_t result = first & 0x3F;
    for (size_t index = 1; index < count; index++) {
        result = (result << 8) | data[*position + index];
    }
    *position += count;
    *value = result;
    return 1;
}

static void masque_fail(OGMASQUEClient *client, int code, const char *format, ...)
{
    va_list arguments;
    va_start(arguments, format);
    pthread_mutex_lock(&client->lock);
    if (client->failure[0] == 0) {
        client->failureCode = code;
        vsnprintf(client->failure, sizeof(client->failure), format, arguments);
    }
    pthread_mutex_unlock(&client->lock);
    va_end(arguments);
}

static int masque_open_udp(const char *host, uint16_t port, int *outFd)
{
    uint8_t addresses[OG_MASQUE_ADDRESS_LIMIT * OG_MASQUE_ADDRESS_RECORD_SIZE];
    memset(addresses, 0, sizeof(addresses));
    int count = OGCoreSocketResolve(host, port, 5.0, addresses,
                                    OG_MASQUE_ADDRESS_LIMIT, NULL);
    if (count <= 0) return 0;
    int family = OGCoreSocketPreferredFamily(host);
    if (family == 0) family = AF_INET;
    OGCoreSocketOrderAddresses(addresses, count, family);
    for (int index = 0; index < count; index++) {
        uint8_t *record = addresses + index * OG_MASQUE_ADDRESS_RECORD_SIZE;
        int addressFamily = record[1];
        if (addressFamily != AF_INET && addressFamily != AF_INET6) continue;
        int fd = socket(addressFamily, SOCK_DGRAM, IPPROTO_UDP);
        if (fd < 0) continue;
        int flags = fcntl(fd, F_GETFL, 0);
        if (flags < 0 || OGCoreSocketPrepare(fd) < 0 ||
            fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0) {
            close(fd);
            continue;
        }
        socklen_t length = 0;
        memcpy(&length, record + 128, sizeof(length));
        if (length == 0 || length > sizeof(struct sockaddr_storage)) {
            close(fd);
            continue;
        }
        if (connect(fd, (const struct sockaddr *)(record + 4), length) != 0) {
            close(fd);
            continue;
        }
        *outFd = fd;
        return 1;
    }
    return 0;
}

static void masque_remove_incoming(OGMASQUEClient *client, uint32_t index)
{
    OGMASQUEIncoming *incoming = &client->h3Incoming[index];
    OGQUICBufferFree(&incoming->buffer);
    if (index + 1 < client->h3IncomingCount) {
        client->h3Incoming[index] = client->h3Incoming[client->h3IncomingCount - 1];
    }
    client->h3IncomingCount--;
    memset(&client->h3Incoming[client->h3IncomingCount], 0, sizeof(OGMASQUEIncoming));
}

static void masque_h3_accept_streams(OGMASQUEClient *client)
{
    for (int guard = 0; guard < 32; guard++) {
        int64_t accepted = OGQUICStreamAccept(client->quic);
        if (accepted < 0) break;
        if (((uint64_t)accepted & 2) == 0) {
            OGQUICStreamReset(client->quic, (uint64_t)accepted, 259, 0);
            continue;
        }
        if (client->h3IncomingCount >= OG_MASQUE_MAX_INCOMING) {
            OGQUICStreamReset(client->quic, (uint64_t)accepted, 259, 0);
            continue;
        }
        OGMASQUEIncoming *incoming = &client->h3Incoming[client->h3IncomingCount++];
        memset(incoming, 0, sizeof(*incoming));
        incoming->stream = (uint64_t)accepted;
    }
}

static int masque_h3_parse_settings(OGMASQUEClient *client, const uint8_t *data,
                                    size_t length)
{
    size_t position = 0;
    while (position < length) {
        uint64_t identifier = 0;
        uint64_t value = 0;
        if (!masque_varint_decode(data, length, &position, &identifier)) return 0;
        if (!masque_varint_decode(data, length, &position, &value)) return 0;
        if ((identifier == OG_MASQUE_SETTINGS_DATAGRAM ||
             identifier == OG_MASQUE_SETTINGS_DATAGRAM_OPT) && value == 1) {
            client->h3DatagramSupported = 1;
        }
    }
    client->h3SettingsReceived = 1;
    return 1;
}

static void masque_h3_process_control(OGMASQUEClient *client, OGMASQUEIncoming *incoming)
{
    while (incoming->buffer.length != 0) {
        size_t position = 0;
        uint64_t frameType = 0;
        uint64_t frameLength = 0;
        if (!masque_varint_decode(incoming->buffer.data, incoming->buffer.length,
                                  &position, &frameType)) break;
        if (!masque_varint_decode(incoming->buffer.data, incoming->buffer.length,
                                  &position, &frameLength)) break;
        if (frameLength > 0x10000) {
            masque_fail(client, 1, "сервер прислал слишком большой кадр HTTP/3");
            return;
        }
        if (position + frameLength > incoming->buffer.length) break;
        if (frameType == 4) {
            if (!masque_h3_parse_settings(client, incoming->buffer.data + position,
                                          (size_t)frameLength)) {
                masque_fail(client, 1, "не удалось разобрать настройки HTTP/3");
                return;
            }
        }
        OGQUICBufferConsume(&incoming->buffer, (uint32_t)(position + frameLength));
    }
}

static void masque_h3_process_incoming(OGMASQUEClient *client)
{
    uint8_t buffer[4096];
    uint32_t index = 0;
    while (index < client->h3IncomingCount) {
        OGMASQUEIncoming *incoming = &client->h3Incoming[index];
        int readClosed = incoming->closed;
        for (int guard = 0; guard < 32; guard++) {
            int closed = 0;
            size_t length = OGQUICStreamRead(client->quic, incoming->stream,
                                             buffer, sizeof(buffer), &closed);
            if (length != 0) {
                if (OGQUICBufferAppend(&incoming->buffer, buffer, length) == 0) {
                    masque_fail(client, 4, "не хватает памяти для потока HTTP/3");
                    return;
                }
            }
            if (closed) {
                incoming->closed = 1;
                readClosed = 1;
            }
            if (length == 0) break;
        }
        if (!incoming->typeKnown) {
            if (incoming->buffer.length != 0) {
                size_t position = 0;
                uint64_t type = 0;
                if (masque_varint_decode(incoming->buffer.data, incoming->buffer.length,
                                         &position, &type)) {
                    incoming->typeKnown = 1;
                    incoming->type = type;
                    OGQUICBufferConsume(&incoming->buffer, (uint32_t)position);
                }
            }
        }
        if (incoming->typeKnown && incoming->type == 0) {
            masque_h3_process_control(client, incoming);
            if (client->failure[0] != 0) return;
        } else if (incoming->typeKnown) {
            OGQUICBufferConsume(&incoming->buffer, incoming->buffer.length);
        }
        int done = readClosed && !OGQUICStreamExists(client->quic, incoming->stream);
        if (incoming->typeKnown && incoming->type == 0 && done && client->closed == 0 &&
            client->failure[0] == 0) {
            masque_fail(client, 1, "сервер закрыл управляющий поток HTTP/3");
            return;
        }
        if (done) {
            masque_remove_incoming(client, index);
        } else {
            index++;
        }
    }
}

static int masque_h3_status_field(void *context, const char *name, const char *value)
{
    if (strcmp(name, ":status") == 0) {
        int *status = (int *)context;
        *status = atoi(value);
    }
    return 1;
}

static int masque_h3_parse_response(OGMASQUEClient *client)
{
    while (client->h3ResponseBuffer.length != 0) {
        size_t position = 0;
        uint64_t frameType = 0;
        uint64_t frameLength = 0;
        if (!masque_varint_decode(client->h3ResponseBuffer.data,
                                  client->h3ResponseBuffer.length,
                                  &position, &frameType)) break;
        if (!masque_varint_decode(client->h3ResponseBuffer.data,
                                  client->h3ResponseBuffer.length,
                                  &position, &frameLength)) break;
        if (frameLength > OG_MASQUE_MAX_CAPSULE) {
            masque_fail(client, 4, "сервер прислал слишком большой ответ HTTP/3");
            return 0;
        }
        if (position + frameLength > client->h3ResponseBuffer.length) break;
        if (frameType == 1 && client->h3ResponseStatus == 0) {
            int status = 0;
            if (!OGQPACKDecode(client->h3ResponseBuffer.data + position,
                               (uint32_t)frameLength, masque_h3_status_field, &status)) {
                masque_fail(client, 1, "не удалось разобрать ответ HTTP/3");
                return 0;
            }
            if (status != 0) client->h3ResponseStatus = status;
        }
        OGQUICBufferConsume(&client->h3ResponseBuffer,
                            (uint32_t)(position + frameLength));
    }
    return 1;
}

static void masque_h3_read_response(OGMASQUEClient *client)
{
    uint8_t buffer[4096];
    int closed = 0;
    for (int guard = 0; guard < 32; guard++) {
        size_t length = OGQUICStreamRead(client->quic, client->h3RequestStream,
                                         buffer, sizeof(buffer), &closed);
        if (length != 0) {
            if (OGQUICBufferAppend(&client->h3ResponseBuffer, buffer, length) == 0) {
                masque_fail(client, 4, "не хватает памяти для ответа HTTP/3");
                return;
            }
        }
        if (closed || length == 0) break;
    }
    if (client->h3ResponseStatus != 0) {
        OGQUICBufferConsume(&client->h3ResponseBuffer, client->h3ResponseBuffer.length);
        return;
    }
    masque_h3_parse_response(client);
    if (closed && client->h3ResponseStatus == 0 && client->failure[0] == 0) {
        masque_fail(client, 1, "сервер закрыл тоннель");
    }
}

static void masque_h3_flush_quic(OGMASQUEClient *client)
{
    uint8_t packet[OG_MASQUE_MAX_DATAGRAM];
    for (int guard = 0; guard < 128; guard++) {
        int length = OGQUICConnectionSend(client->quic, packet, sizeof(packet),
                                          masque_now_ms());
        if (length <= 0) break;
        OGCoreSocketSend(client->udpFd, packet, (size_t)length);
    }
}

static int masque_h3_receive_udp(OGMASQUEClient *client)
{
    uint8_t packet[OG_MASQUE_MAX_DATAGRAM];
    int receivedAny = 0;
    for (int guard = 0; guard < 256; guard++) {
        ssize_t length = recv(client->udpFd, packet, sizeof(packet), 0);
        if (length <= 0) break;
        OGQUICConnectionReceive(client->quic, packet, (size_t)length, masque_now_ms());
        receivedAny = 1;
    }
    return receivedAny;
}

static void masque_h3_handle_datagrams(OGMASQUEClient *client)
{
    uint8_t datagram[OG_MASQUE_MAX_DATAGRAM];
    for (int guard = 0; guard < 256; guard++) {
        size_t length = OGQUICDatagramReceive(client->quic, datagram, sizeof(datagram));
        if (length == 0) break;
        size_t position = 0;
        uint64_t quarter = 0;
        uint64_t context = 0;
        if (!masque_varint_decode(datagram, length, &position, &quarter)) continue;
        if (quarter != client->h3QuarterStreamId) continue;
        if (!masque_varint_decode(datagram, length, &position, &context)) continue;
        if (context != 0 || position >= length) continue;
        if (client->onPacket != NULL) {
            client->onPacket(client->context, datagram + position, length - position);
        }
    }
}

static void masque_h3_send_queued(OGMASQUEClient *client)
{
    while (client->queueHead != NULL) {
        OGMASQUEPacket *packet = client->queueHead;
        client->queueHead = packet->next;
        if (client->queueHead == NULL) client->queueTail = NULL;
        if (client->queueCount != 0) client->queueCount--;
        uint8_t datagram[OG_MASQUE_MAX_DATAGRAM];
        size_t position = 0;
        position += masque_varint_encode(datagram + position, client->h3QuarterStreamId);
        position += masque_varint_encode(datagram + position, 0);
        if (position + packet->length > sizeof(datagram)) {
            free(packet);
            continue;
        }
        memcpy(datagram + position, packet->bytes, packet->length);
        position += packet->length;
        OGQUICDatagramSend(client->quic, datagram, position);
        free(packet);
    }
}

static void masque_h3_process(OGMASQUEClient *client)
{
    masque_h3_accept_streams(client);
    masque_h3_process_incoming(client);
    masque_h3_read_response(client);
    if (client->failure[0] != 0) return;
    masque_h3_handle_datagrams(client);
    masque_h3_send_queued(client);
    masque_h3_flush_quic(client);
}

static void masque_h3_failure_from_quic(OGMASQUEClient *client)
{
    uint64_t code = 0;
    int failure = 1;
    if (OGQUICConnectionPeerCloseError(client->quic, &code)) {
        if (code == 298 || code == 299 || code == 300 || code == 301 ||
            code == 302 || code == 304 || code == 305 || code == 372) {
            failure = 3;
        }
    }
    const char *message = OGQUICConnectionError(client->quic);
    masque_fail(client, failure, "%s",
                (message != NULL && message[0] != 0) ? message : "сервер закрыл соединение");
}

static int masque_h3_poll(OGMASQUEClient *client, int timeout)
{
    struct pollfd pollfds[2];
    pollfds[0].fd = client->udpFd;
    pollfds[0].events = POLLIN;
    pollfds[0].revents = 0;
    pollfds[1].fd = client->pipeRead;
    pollfds[1].events = POLLIN;
    pollfds[1].revents = 0;
    pthread_mutex_unlock(&client->lock);
    int ready = poll(pollfds, 2, timeout);
    pthread_mutex_lock(&client->lock);
    if (ready > 0 && (pollfds[1].revents & POLLIN)) {
        char discard[64];
        while (read(client->pipeRead, discard, sizeof(discard)) > 0) {}
    }
    if (ready > 0 && (pollfds[0].revents & POLLIN)) masque_h3_receive_udp(client);
    OGQUICConnectionHandleTimeout(client->quic, masque_now_ms());
    return ready;
}

static void *masque_h3_worker(void *argument)
{
    OGMASQUEClient *client = (OGMASQUEClient *)argument;
    pthread_mutex_lock(&client->lock);
    while (client->closed == 0) {
        if (OGQUICConnectionState(client->quic) != 1) {
            masque_h3_failure_from_quic(client);
            break;
        }
        masque_h3_process(client);
        if (client->failure[0] != 0) break;
        masque_h3_poll(client, 100);
    }
    client->connected = 0;
    pthread_mutex_unlock(&client->lock);
    return NULL;
}

static int masque_h2_read(void *context, void *buffer, size_t capacity)
{
    OGMASQUEClient *client = (OGMASQUEClient *)context;
    return (int)OGCoreTLSRead(client->tls, buffer, capacity);
}

static int masque_h2_write(void *context, const void *buffer, size_t length)
{
    OGMASQUEClient *client = (OGMASQUEClient *)context;
    return OGCoreTLSWrite(client->tls, buffer, length);
}

static int masque_h2_pending(void *context)
{
    OGMASQUEClient *client = (OGMASQUEClient *)context;
    return OGCoreTLSPending(client->tls);
}

static int masque_h2_descriptor(void *context)
{
    OGMASQUEClient *client = (OGMASQUEClient *)context;
    return client->tcpFd;
}

static int masque_h2_parse_capsules(OGMASQUEClient *client)
{
    while (client->h2CapsuleBuffer.length != 0) {
        size_t position = 0;
        uint64_t type = 0;
        uint64_t length = 0;
        if (!masque_varint_decode(client->h2CapsuleBuffer.data,
                                  client->h2CapsuleBuffer.length,
                                  &position, &type)) break;
        if (!masque_varint_decode(client->h2CapsuleBuffer.data,
                                  client->h2CapsuleBuffer.length,
                                  &position, &length)) break;
        if (length > OG_MASQUE_MAX_CAPSULE) {
            masque_fail(client, 4, "сервер прислал слишком большую капсулу");
            return 0;
        }
        if (position + length > client->h2CapsuleBuffer.length) break;
        if (type == 0 && length != 0 && client->onPacket != NULL) {
            client->onPacket(client->context, client->h2CapsuleBuffer.data + position,
                             (size_t)length);
        }
        OGQUICBufferConsume(&client->h2CapsuleBuffer, (uint32_t)(position + length));
    }
    return 1;
}

static int masque_h2_receive_capsules(OGMASQUEClient *client)
{
    uint8_t buffer[792];
    int result = 0;
    for (int guard = 0; guard < 64; guard++) {
        result = OGCoreH2Receive(client->h2, (uint32_t)client->h2Stream,
                                 buffer, sizeof(buffer));
        if (result < 1) break;
        if (OGQUICBufferAppend(&client->h2CapsuleBuffer, buffer, (size_t)result) == 0) {
            masque_fail(client, 4, "не хватает памяти для капсул HTTP/2");
            return 0;
        }
    }
    if (result != -2) {
        masque_fail(client, 1, "сервер закрыл туннель");
        return 0;
    }
    return masque_h2_parse_capsules(client);
}

static int masque_h2_send_queued(OGMASQUEClient *client)
{
    while (client->queueHead != NULL) {
        OGMASQUEPacket *packet = client->queueHead;
        size_t headerLength = 1 + masque_varint_length(packet->length);
        int64_t window = OGCoreH2SendWindow(client->h2, (uint32_t)client->h2Stream);
        if (window < (int64_t)(headerLength + packet->length)) break;
        uint8_t *buffer = (uint8_t *)malloc(headerLength + packet->length);
        if (buffer == NULL) {
            masque_fail(client, 4, "не хватает памяти");
            return 0;
        }
        size_t position = 0;
        buffer[position++] = 0;
        position += masque_varint_encode(buffer + position, packet->length);
        memcpy(buffer + position, packet->bytes, packet->length);
        position += packet->length;
        if (!OGCoreH2Send(client->h2, (uint32_t)client->h2Stream, buffer,
                          position, 0)) {
            free(buffer);
            masque_fail(client, 1, "не удалось отправить пакет через HTTP/2");
            return 0;
        }
        free(buffer);
        client->queueHead = packet->next;
        if (client->queueHead == NULL) client->queueTail = NULL;
        if (client->queueCount != 0) client->queueCount--;
        free(packet);
    }
    return 1;
}

static void masque_h2_handle_alert(OGMASQUEClient *client, int alert)
{
    if (alert == 42 || alert == 43 || alert == 44 || alert == 45 ||
        alert == 46 || alert == 48 || alert == 49 || alert == 116) {
        masque_fail(client, 3, "сервер отклонил ключ устройства (alert %d)", alert);
    } else {
        masque_fail(client, 1, "сервер закрыл HTTP/2-соединение");
    }
}

static int masque_h2_pump_once(OGMASQUEClient *client)
{
    int result = OGCoreH2Pump(client->h2);
    if (result == -2) return 1;
    if (result <= 0) {
        int alert = OGCoreTLSPeerAlert(client->tls);
        if (alert >= 1) masque_h2_handle_alert(client, alert);
        else masque_fail(client, 1, "сервер закрыл HTTP/2-соединение");
        return 0;
    }
    return 1;
}

static int masque_h2_wait_pump(OGMASQUEClient *client, int timeout)
{
    if (OGCoreH2Pending(client->h2) != 0) {
        return masque_h2_pump_once(client);
    }
    struct pollfd pollfds[2];
    pollfds[0].fd = client->tcpFd;
    pollfds[0].events = POLLIN;
    pollfds[0].revents = 0;
    pollfds[1].fd = client->pipeRead;
    pollfds[1].events = POLLIN;
    pollfds[1].revents = 0;
    pthread_mutex_unlock(&client->lock);
    int ready = poll(pollfds, 2, timeout);
    pthread_mutex_lock(&client->lock);
    if (ready <= 0) return 1;
    int shouldPump = 0;
    if (pollfds[1].revents & POLLIN) {
        char discard[64];
        while (read(client->pipeRead, discard, sizeof(discard)) > 0) {}
    }
    if (pollfds[0].revents & (POLLIN | POLLHUP | POLLERR)) shouldPump = 1;
    if (OGCoreH2Pending(client->h2) != 0) shouldPump = 1;
    if (!shouldPump) return 1;
    return masque_h2_pump_once(client);
}

static void *masque_h2_worker(void *argument)
{
    OGMASQUEClient *client = (OGMASQUEClient *)argument;
    pthread_mutex_lock(&client->lock);
    while (client->closed == 0) {
        if (!masque_h2_wait_pump(client, 250)) break;
        if (client->failure[0] != 0) break;
        if (!masque_h2_receive_capsules(client)) break;
        if (!masque_h2_send_queued(client)) break;
        int64_t pingAge = OGCoreH2PingAgeMillis(client->h2);
        if (pingAge >= 20000) {
            masque_fail(client, 1, "сервер перестал отвечать на HTTP/2-пинг");
            break;
        }
        int64_t idle = OGCoreH2IdleMillis(client->h2);
        if (idle > 15000 && !OGCoreH2SendPing(client->h2)) {
            masque_fail(client, 1, "не удалось отправить HTTP/2-пинг");
            break;
        }
    }
    client->connected = 0;
    pthread_mutex_unlock(&client->lock);
    return NULL;
}

static EVP_PKEY *masque_parse_peer_key(const void *bytes, uint32_t length)
{
    if (bytes == NULL || length == 0) return NULL;
    const unsigned char *cursor = (const unsigned char *)bytes;
    EVP_PKEY *key = d2i_PUBKEY(NULL, &cursor, (long)length);
    if (key != NULL) return key;
    const uint8_t *raw = (const uint8_t *)bytes;
    uint8_t uncompressed[65];
    const uint8_t *point = raw;
    long pointLength = (long)length;
    if (length == 64) {
        uncompressed[0] = 4;
        memcpy(uncompressed + 1, raw, 64);
        point = uncompressed;
        pointLength = 65;
    } else if (length != 65 || raw[0] != 4) {
        ERR_clear_error();
        return NULL;
    }
    EC_KEY *ec = EC_KEY_new_by_curve_name(NID_X9_62_prime256v1);
    if (ec == NULL) return NULL;
    const unsigned char *pointCursor = point;
    if (o2i_ECPublicKey(&ec, &pointCursor, pointLength) == NULL) {
        EC_KEY_free(ec);
        ERR_clear_error();
        return NULL;
    }
    key = EVP_PKEY_new();
    if (key == NULL || EVP_PKEY_assign_EC_KEY(key, ec) != 1) {
        EVP_PKEY_free(key);
        EC_KEY_free(ec);
        ERR_clear_error();
        return NULL;
    }
    ERR_clear_error();
    return key;
}

static void masque_destroy(OGMASQUEClient *client)
{
    if (client == NULL) return;
    while (client->queueHead != NULL) {
        OGMASQUEPacket *packet = client->queueHead;
        client->queueHead = packet->next;
        free(packet);
    }
    for (uint32_t index = 0; index < client->h3IncomingCount; index++) {
        OGQUICBufferFree(&client->h3Incoming[index].buffer);
    }
    OGQUICBufferFree(&client->h3ResponseBuffer);
    OGQUICBufferFree(&client->h2CapsuleBuffer);
    if (client->h2 != NULL) {
        if (client->h2Stream >= 1 && !OGCoreH2Failed(client->h2)) {
            OGCoreH2Close(client->h2, (uint32_t)client->h2Stream);
        }
        OGCoreH2Destroy(client->h2);
    }
    if (client->tls != NULL) OGCoreTLSClose(client->tls);
    if (client->quic != NULL) {
        if (OGQUICConnectionState(client->quic) == 1 && client->udpFd >= 0) {
            OGQUICConnectionClose(client->quic, 256, 0, "");
            uint8_t packet[OG_MASQUE_MAX_DATAGRAM];
            for (int guard = 0; guard < 128; guard++) {
                int length = OGQUICConnectionSend(client->quic, packet, sizeof(packet),
                                                  masque_now_ms());
                if (length <= 0) break;
                OGCoreSocketSend(client->udpFd, packet, (size_t)length);
            }
        }
        OGQUICConnectionDestroy(client->quic);
    }
    if (client->udpFd >= 0) close(client->udpFd);
    if (client->tcpFd >= 0) close(client->tcpFd);
    if (client->pipeRead >= 0) close(client->pipeRead);
    if (client->pipeWrite >= 0) close(client->pipeWrite);
    pthread_mutex_destroy(&client->lock);
    free(client);
}

static void masque_set_status(int *status, int value)
{
    if (status != NULL) *status = value;
}

static int masque_start_thread(OGMASQUEClient *client, void *(*worker)(void *))
{
    if (pthread_create(&client->thread, NULL, worker, client) != 0) {
        client->threadStarted = 0;
        return 0;
    }
    client->threadStarted = 1;
    return 1;
}

OGMASQUEClient *OGMASQUEClientCreate(const OGMASQUEClientConfig *config,
                                     int *status, char *errorText,
                                     size_t errorTextLength)
{
    if (status != NULL) *status = 0;
    if (errorText != NULL && errorTextLength != 0) errorText[0] = 0;
    if (config == NULL || config->endpoint == NULL || config->endpoint[0] == 0 ||
        config->serverName == NULL || config->serverName[0] == 0 ||
        config->tlsName == NULL || config->tlsName[0] == 0 ||
        config->tlsKey == NULL || config->certificate == NULL ||
        config->certificateLength == 0 || config->peerPublicKey == NULL ||
        config->peerPublicKeyLength == 0 || config->onPacket == NULL ||
        errorText == NULL || errorTextLength == 0) {
        masque_set_status(status, 4);
        if (errorText != NULL && errorTextLength != 0) {
            snprintf(errorText, errorTextLength, "не заданы параметры MASQUE");
        }
        return NULL;
    }
    OGMASQUEClient *client = (OGMASQUEClient *)calloc(1, sizeof(*client));
    if (client == NULL) {
        masque_set_status(status, 4);
        snprintf(errorText, errorTextLength, "не хватает памяти");
        return NULL;
    }
    client->transport = config->transport;
    client->onPacket = config->onPacket;
    client->context = config->context;
    client->udpFd = -1;
    client->tcpFd = -1;
    client->pipeRead = -1;
    client->pipeWrite = -1;
    pthread_mutexattr_t attributes;
    pthread_mutexattr_init(&attributes);
    pthread_mutexattr_settype(&attributes, PTHREAD_MUTEX_RECURSIVE);
    int mutexInitialized = pthread_mutex_init(&client->lock, &attributes) == 0;
    pthread_mutexattr_destroy(&attributes);
    if (!mutexInitialized) {
        free(client);
        masque_set_status(status, 4);
        snprintf(errorText, errorTextLength, "не удалось создать блокировку");
        return NULL;
    }
    int descriptors[2] = { -1, -1 };
    if (pipe(descriptors) != 0) {
        pthread_mutex_destroy(&client->lock);
        free(client);
        masque_set_status(status, 4);
        snprintf(errorText, errorTextLength, "не удалось создать канал пробуждения");
        return NULL;
    }
    client->pipeRead = descriptors[0];
    client->pipeWrite = descriptors[1];
    fcntl(client->pipeRead, F_SETFL, fcntl(client->pipeRead, F_GETFL, 0) | O_NONBLOCK);
    fcntl(client->pipeWrite, F_SETFL, fcntl(client->pipeWrite, F_GETFL, 0) | O_NONBLOCK);

    int failure = 0;
    if (config->transport == 0) {
        if (!masque_open_udp(config->endpoint, config->port, &client->udpFd)) {
            snprintf(errorText, errorTextLength, "не удалось найти адрес %s", config->endpoint);
            masque_destroy(client);
            masque_set_status(status, 1);
            return NULL;
        }
        OGQUICConfig quicConfig;
        memset(&quicConfig, 0, sizeof(quicConfig));
        quicConfig.server_name = config->serverName;
        quicConfig.alpn = "h3";
        quicConfig.idle_timeout_ms = 30000;
        quicConfig.handshake_timeout_ms = 10000;
        quicConfig.enable_datagrams = 1;
        quicConfig.identity_key = config->tlsKey;
        quicConfig.client_certificate = config->certificate;
        quicConfig.client_certificate_length = config->certificateLength;
        quicConfig.server_public_key = config->peerPublicKey;
        quicConfig.server_public_key_length = config->peerPublicKeyLength;
        quicConfig.use_p256 = 1;
        quicConfig.connection_id_length = 20;
        client->quic = OGQUICConnectionCreate(&quicConfig, masque_now_ms());
        if (client->quic == NULL) {
            snprintf(errorText, errorTextLength, "не удалось создать QUIC-соединение");
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        uint64_t deadline = masque_now_ms() + 10000;
        while (OGQUICConnectionState(client->quic) == 0 && masque_now_ms() < deadline) {
            masque_h3_flush_quic(client);
            struct pollfd pollfd;
            pollfd.fd = client->udpFd;
            pollfd.events = POLLIN;
            pollfd.revents = 0;
            if (poll(&pollfd, 1, 50) > 0 && (pollfd.revents & POLLIN)) {
                masque_h3_receive_udp(client);
            }
            OGQUICConnectionHandleTimeout(client->quic, masque_now_ms());
        }
        if (OGQUICConnectionState(client->quic) != 1) {
            const char *message = OGQUICConnectionError(client->quic);
            snprintf(errorText, errorTextLength, "%s",
                     (message != NULL && message[0] != 0) ? message :
                     "сервер не ответил на QUIC-рукопожатие");
            uint64_t closeCode = 0;
            int resultStatus = 2;
            if (OGQUICConnectionPeerCloseError(client->quic, &closeCode) &&
                (closeCode == 298 || closeCode == 299 || closeCode == 300 ||
                 closeCode == 301 || closeCode == 302 || closeCode == 304 ||
                 closeCode == 305 || closeCode == 372)) {
                resultStatus = 3;
            }
            masque_destroy(client);
            masque_set_status(status, resultStatus);
            return NULL;
        }
        uint8_t settings[8] = { 0x00, 0x04, 0x05, 0x33, 0x01, 0x42, 0x76, 0x01 };
        client->h3ControlStream = OGQUICStreamOpen(client->quic, 0);
        client->h3RequestStream = OGQUICStreamOpen(client->quic, 1);
        if (client->h3ControlStream == UINT64_MAX ||
            client->h3RequestStream == UINT64_MAX ||
            (int64_t)client->h3ControlStream < 0 ||
            (int64_t)client->h3RequestStream < 0 ||
            OGQUICStreamWrite(client->quic, client->h3ControlStream, settings,
                              sizeof(settings), 0) != (int)sizeof(settings)) {
            snprintf(errorText, errorTextLength, "не удалось открыть потоки HTTP/3");
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        client->h3QuarterStreamId = client->h3RequestStream >> 2;
        deadline = masque_now_ms() + 10000;
        while (masque_now_ms() < deadline && client->h3SettingsReceived == 0) {
            if (OGQUICConnectionState(client->quic) != 1) break;
            masque_h3_process(client);
            if (client->failure[0] != 0) break;
            struct pollfd pollfd;
            pollfd.fd = client->udpFd;
            pollfd.events = POLLIN;
            pollfd.revents = 0;
            if (poll(&pollfd, 1, 50) > 0 && (pollfd.revents & POLLIN)) {
                masque_h3_receive_udp(client);
            }
            OGQUICConnectionHandleTimeout(client->quic, masque_now_ms());
        }
        if (client->failure[0] != 0) {
            snprintf(errorText, errorTextLength, "%s", client->failure);
            int code = client->failureCode != 0 ? client->failureCode : 2;
            masque_destroy(client);
            masque_set_status(status, code);
            return NULL;
        }
        if (client->h3SettingsReceived == 0) {
            snprintf(errorText, errorTextLength, "сервер не прислал настройки HTTP/3");
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        if (client->h3DatagramSupported == 0) {
            snprintf(errorText, errorTextLength, "сервер не поддерживает HTTP-датаграммы");
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        uint8_t block[1024];
        memset(block, 0, sizeof(block));
        size_t position = 2;
        position += (size_t)OGQPACKIndexed(block + position, 0x0F);
        position += OGQPACKLiteral(block + position, ":protocol", "cf-connect-ip");
        position += (size_t)OGQPACKIndexed(block + position, 0x17);
        position += OGQPACKNameReference(block + position, 0, config->tlsName);
        position += (size_t)OGQPACKIndexed(block + position, 1);
        position += OGQPACKLiteral(block + position, "capsule-protocol", "?1");
        uint8_t frame[1200];
        size_t frameLength = 0;
        frame[frameLength++] = 0x01;
        frameLength += masque_varint_encode(frame + frameLength, position);
        if (frameLength + position > sizeof(frame)) {
            snprintf(errorText, errorTextLength, "не удалось отправить запрос CONNECT-IP");
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        memcpy(frame + frameLength, block, position);
        frameLength += position;
        if (OGQUICStreamWrite(client->quic, client->h3RequestStream, frame,
                              (uint32_t)frameLength, 0) != (int)frameLength) {
            snprintf(errorText, errorTextLength, "не удалось отправить запрос CONNECT-IP");
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        deadline = masque_now_ms() + 10000;
        while (masque_now_ms() < deadline && client->h3ResponseStatus == 0) {
            if (OGQUICConnectionState(client->quic) != 1) break;
            masque_h3_process(client);
            if (client->failure[0] != 0) break;
            struct pollfd pollfd;
            pollfd.fd = client->udpFd;
            pollfd.events = POLLIN;
            pollfd.revents = 0;
            if (poll(&pollfd, 1, 50) > 0 && (pollfd.revents & POLLIN)) {
                masque_h3_receive_udp(client);
            }
            OGQUICConnectionHandleTimeout(client->quic, masque_now_ms());
        }
        if (client->failure[0] != 0) {
            snprintf(errorText, errorTextLength, "%s", client->failure);
            int code = client->failureCode != 0 ? client->failureCode : 2;
            masque_destroy(client);
            masque_set_status(status, code);
            return NULL;
        }
        if (client->h3ResponseStatus == 0) {
            const char *message = OGQUICConnectionError(client->quic);
            snprintf(errorText, errorTextLength, "%s",
                     (message != NULL && message[0] != 0) ? message :
                     "сервер не ответил на CONNECT-IP");
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        int responseStatus = client->h3ResponseStatus;
        if (responseStatus < 200 || responseStatus >= 300) {
            snprintf(errorText, errorTextLength, "сервер отклонил CONNECT-IP (HTTP %d)",
                     responseStatus);
            masque_destroy(client);
            masque_set_status(status, responseStatus == 403 ? 3 : 4);
            return NULL;
        }
        uint32_t maximum = OGQUICDatagramMaximum(client->quic);
        size_t headerLength = masque_varint_length(client->h3QuarterStreamId) + 1;
        uint32_t limit = maximum > headerLength ? maximum - (uint32_t)headerLength : 0;
        if (limit > 1280) limit = 1280;
        if (limit <= 575) {
            snprintf(errorText, errorTextLength,
                     "сервер разрешает слишком маленькие датаграммы (%u байт)", limit);
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        client->packetLimit = limit;
        client->connected = 1;
        if (!masque_start_thread(client, masque_h3_worker)) {
            snprintf(errorText, errorTextLength, "не удалось запустить поток MASQUE");
            masque_destroy(client);
            masque_set_status(status, 4);
            return NULL;
        }
        masque_set_status(status, 0);
        return client;
    }

    client->tcpFd = OGCoreSocketConnect(config->endpoint, config->port, 8.0,
                                        &failure, NULL);
    if (client->tcpFd < 0) {
        snprintf(errorText, errorTextLength, "не удалось подключиться к %s:%u",
                 config->endpoint, (unsigned int)config->port);
        masque_destroy(client);
        masque_set_status(status, 1);
        return NULL;
    }
    int flags = fcntl(client->tcpFd, F_GETFL, 0);
    if (flags >= 0) fcntl(client->tcpFd, F_SETFL, flags | O_NONBLOCK);
    int noDelay = 1;
    setsockopt(client->tcpFd, IPPROTO_TCP, TCP_NODELAY, &noDelay, sizeof(noDelay));

    EVP_PKEY *peerKey = masque_parse_peer_key(config->peerPublicKey,
                                              config->peerPublicKeyLength);
    if (peerKey == NULL) {
        snprintf(errorText, errorTextLength, "не удалось разобрать ключ сервера");
        masque_destroy(client);
        masque_set_status(status, 4);
        return NULL;
    }
    static const char *alpn[] = { "h2" };
    OGCoreTLSConfig tlsConfig;
    memset(&tlsConfig, 0, sizeof(tlsConfig));
    tlsConfig.sni = config->serverName;
    tlsConfig.alpn = alpn;
    tlsConfig.alpnCount = 1;
    tlsConfig.profile = 0;
    tlsConfig.timeoutMs = 10000;
    tlsConfig.clientKey = config->tlsKey;
    tlsConfig.clientCertificate = config->certificate;
    tlsConfig.clientCertificateLength = config->certificateLength;
    tlsConfig.pinnedPublicKey = peerKey;
    OGCoreTLSResult tlsResult;
    memset(&tlsResult, 0, sizeof(tlsResult));
    client->tls = OGCoreTLSConnect(client->tcpFd, &tlsConfig, &tlsResult);
    EVP_PKEY_free(peerKey);
    if (client->tls == NULL) {
        int code = 2;
        if (tlsResult.status == OGCoreTLSStatusClosed ||
            tlsResult.status == OGCoreTLSStatusTimeout) {
            code = 1;
        } else if (tlsResult.status == OGCoreTLSStatusReality) {
            code = 3;
        } else if (tlsResult.status == OGCoreTLSStatusAlert &&
                   (tlsResult.alert == 42 || tlsResult.alert == 43 ||
                    tlsResult.alert == 44 || tlsResult.alert == 45 ||
                    tlsResult.alert == 46 || tlsResult.alert == 48 ||
                    tlsResult.alert == 49 || tlsResult.alert == 116)) {
            code = 3;
        }
        if (tlsResult.status == OGCoreTLSStatusClosed ||
            tlsResult.status == OGCoreTLSStatusTimeout) {
            snprintf(errorText, errorTextLength, "сервер не ответил на TLS-рукопожатие");
        } else if (tlsResult.status == OGCoreTLSStatusAlert) {
            snprintf(errorText, errorTextLength,
                     "сервер прервал TLS-рукопожатие (alert %d)", tlsResult.alert);
        } else if (tlsResult.status == OGCoreTLSStatusCertificate) {
            snprintf(errorText, errorTextLength, "ключ сервера не совпадает с ожидаемым");
        } else {
            snprintf(errorText, errorTextLength,
                     "TLS-рукопожатие не удалось (статус %d)", tlsResult.status);
        }
        masque_destroy(client);
        masque_set_status(status, code);
        return NULL;
    }
    if (strcmp(tlsResult.alpn, "h2") != 0) {
        snprintf(errorText, errorTextLength, "сервер не согласовал HTTP/2");
        masque_destroy(client);
        masque_set_status(status, 4);
        return NULL;
    }
    OGCoreH2Callbacks callbacks;
    memset(&callbacks, 0, sizeof(callbacks));
    callbacks.context = client;
    callbacks.read = masque_h2_read;
    callbacks.write = masque_h2_write;
    callbacks.pending = masque_h2_pending;
    callbacks.descriptor = masque_h2_descriptor;
    client->h2 = OGCoreH2Create(&callbacks, 0);
    if (client->h2 == NULL) {
        snprintf(errorText, errorTextLength, "не удалось создать HTTP/2-соединение");
        masque_destroy(client);
        masque_set_status(status, 4);
        return NULL;
    }
    char authority[300];
    snprintf(authority, sizeof(authority), "%s:443", config->tlsName);
    const char *headers[8] = {
        ":method", "CONNECT",
        ":authority", authority,
        "cf-connect-proto", "cf-connect-ip",
        "pq-enabled", "false"
    };
    client->h2Stream = OGCoreH2Request(client->h2, headers, 4, 0, 0);
    if (client->h2Stream <= -1) {
        snprintf(errorText, errorTextLength, "не удалось отправить запрос CONNECT-IP");
        masque_destroy(client);
        masque_set_status(status, 4);
        return NULL;
    }
    uint64_t deadline = masque_now_ms() + 10000;
    while (masque_now_ms() < deadline) {
        int h2Status = OGCoreH2Status(client->h2, (uint32_t)client->h2Stream);
        if (h2Status != 0 || OGCoreH2Failed(client->h2) != 0) break;
        int pumpResult = OGCoreH2Pump(client->h2);
        if (pumpResult == 0 || (pumpResult < 0 && pumpResult != -2)) break;
        if (OGCoreH2Status(client->h2, (uint32_t)client->h2Stream) != 0 ||
            OGCoreH2Failed(client->h2) != 0) break;
        struct pollfd pollfd;
        pollfd.fd = client->tcpFd;
        pollfd.events = POLLIN;
        pollfd.revents = 0;
        poll(&pollfd, 1, 100);
    }
    int h2Status = OGCoreH2Status(client->h2, (uint32_t)client->h2Stream);
    if (h2Status == 0) {
        int alert = OGCoreTLSPeerAlert(client->tls);
        if (alert >= 1) masque_h2_handle_alert(client, alert);
        else masque_fail(client, 1, "сервер не ответил на CONNECT-IP");
        snprintf(errorText, errorTextLength, "%s",
                 client->failure[0] != 0 ? client->failure :
                 "сервер не ответил на CONNECT-IP");
        int code = client->failureCode != 0 ? client->failureCode : 4;
        masque_destroy(client);
        masque_set_status(status, code);
        return NULL;
    }
    if (h2Status < 200 || h2Status >= 300) {
        snprintf(errorText, errorTextLength, "сервер отклонил CONNECT-IP (HTTP %d)",
                 h2Status);
        masque_destroy(client);
        masque_set_status(status, h2Status == 403 ? 3 : 4);
        return NULL;
    }
    client->packetLimit = 1280;
    client->connected = 1;
    if (!masque_start_thread(client, masque_h2_worker)) {
        snprintf(errorText, errorTextLength, "не удалось запустить поток MASQUE");
        masque_destroy(client);
        masque_set_status(status, 4);
        return NULL;
    }
    masque_set_status(status, 0);
    return client;
}

unsigned int OGMASQUEClientPacketLimit(OGMASQUEClient *client)
{
    if (client == NULL) return 0;
    return client->packetLimit;
}

int OGMASQUEClientAlive(OGMASQUEClient *client)
{
    if (client == NULL) return 0;
    pthread_mutex_lock(&client->lock);
    int alive = client->connected != 0 && client->closed == 0;
    pthread_mutex_unlock(&client->lock);
    return alive;
}

int OGMASQUEClientFailure(OGMASQUEClient *client, char *errorText,
                          size_t errorTextLength)
{
    int code = 0;
    if (errorText != NULL && errorTextLength != 0) errorText[0] = 0;
    if (client == NULL) return 0;
    pthread_mutex_lock(&client->lock);
    if (client->failure[0] != 0) code = client->failureCode;
    if (errorText != NULL && errorTextLength != 0) {
        snprintf(errorText, errorTextLength, "%s", client->failure);
    }
    pthread_mutex_unlock(&client->lock);
    return code;
}

int OGMASQUEClientSend(OGMASQUEClient *client, const void *bytes, size_t length)
{
    if (client == NULL || bytes == NULL || length == 0) return 0;
    if (length > client->packetLimit) return 0;
    OGMASQUEPacket *packet = (OGMASQUEPacket *)malloc(sizeof(OGMASQUEPacket) + length);
    if (packet == NULL) return 0;
    packet->next = NULL;
    packet->length = (uint32_t)length;
    memcpy(packet->bytes, bytes, length);
    pthread_mutex_lock(&client->lock);
    if (client->connected == 0 || client->closed != 0 ||
        client->queueCount >= OG_MASQUE_MAX_QUEUE) {
        pthread_mutex_unlock(&client->lock);
        free(packet);
        return 0;
    }
    if (client->queueTail != NULL) client->queueTail->next = packet;
    else client->queueHead = packet;
    client->queueTail = packet;
    client->queueCount++;
    char wake = 1;
    if (client->pipeWrite >= 0) write(client->pipeWrite, &wake, 1);
    pthread_mutex_unlock(&client->lock);
    return 1;
}

void OGMASQUEClientClose(OGMASQUEClient *client)
{
    if (client == NULL) return;
    pthread_mutex_lock(&client->lock);
    client->closed = 1;
    char wake = 1;
    if (client->pipeWrite >= 0) write(client->pipeWrite, &wake, 1);
    pthread_mutex_unlock(&client->lock);
    if (client->threadStarted != 0) {
        pthread_join(client->thread, NULL);
        client->threadStarted = 0;
    }
    masque_destroy(client);
}
