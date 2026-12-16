#include "OGHysteriaClient.h"

#include "OGCoreQUIC.h"
#include "OGCoreQPACK.h"
#include "monocypher.h"

#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <mach/mach_time.h>
#include <netinet/in.h>
#include <poll.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

/* socket helpers restored in OGCoreSocket, declared here so this module can be
 * compiled while that translation unit is still being rebuilt */
int OGCoreSocketPrepare(int fd);
ssize_t OGCoreSocketSend(int fd, const void *bytes, size_t size);
int OGCoreSocketResolve(const char *host, uint16_t port, double timeout,
                        void *addresses, int maximum, int *status);
int OGCoreSocketPreferredFamily(const char *host);
int OGCoreSocketRememberFamily(const char *host, int family);
int OGCoreSocketOrderAddresses(void *addresses, int count, int family);
int OGCoreWriteSOCKSDatagramHeader(uint8_t *buffer, unsigned int capacity,
                                   const char *host, uint16_t port);

#define OG_HYSTERIA_ADDRESS_RECORD_SIZE 132
#define OG_HYSTERIA_ADDRESS_LIMIT 16
#define OG_HYSTERIA_MAX_DATAGRAM 1200
#define OG_HYSTERIA_MAX_QUEUE 512
#define OG_HYSTERIA_MAX_FRAGMENTS 8
#define OG_HYSTERIA_MAX_STREAMS 16
#define OG_HYSTERIA_IDLE_TIMEOUT_MS 120000

typedef struct OGHysteriaStream OGHysteriaStream;
typedef struct OGHysteriaAssociation OGHysteriaAssociation;
typedef struct OGHysteriaPacket OGHysteriaPacket;
typedef struct OGHysteriaReassembly OGHysteriaReassembly;

struct OGHysteriaPacket {
    OGHysteriaPacket *next;
    uint32_t sessionId;
    uint16_t packetId;
    uint16_t reserved;
    uint32_t addressLength;
    uint32_t payloadLength;
    uint32_t reserved2;
    char address[300];
    uint8_t payload[];
};

struct OGHysteriaStream {
    OGHysteriaClient *client;
    int fd;
    uint64_t stream;
    int state;
    int result;
    int done;
    OGQUICBuffer sendBuffer;
    OGQUICBuffer headerBuffer;
    OGQUICBuffer responseBuffer;
    int readClosed;
    int remoteClosed;
    int finSent;
    int shutdownWrite;
    uint64_t startedAt;
    OGHysteriaStream *next;
};

struct OGHysteriaAssociation {
    OGHysteriaClient *client;
    uint32_t sessionId;
    int descriptorFd;
    int internalFd;
    OGHysteriaAssociation *next;
};

struct OGHysteriaReassembly {
    int active;
    uint32_t sessionId;
    uint16_t packetId;
    uint8_t fragmentCount;
    uint8_t receivedCount;
    uint64_t startedAt;
    char address[300];
    OGQUICBuffer fragments[OG_HYSTERIA_MAX_FRAGMENTS];
    uint8_t received[OG_HYSTERIA_MAX_FRAGMENTS];
};

struct OGHysteriaClient {
    pthread_mutex_t lock;
    pthread_cond_t cond;
    uint32_t refcount;
    OGHysteriaClientConfig config;
    char *caPem;
    int connected;
    int closed;
    int udpEnabled;
    OGHysteriaStream *tcpStreams;
    OGHysteriaAssociation *udpAssociations;
    OGHysteriaPacket *packetHead;
    OGHysteriaPacket *packetTail;
    uint32_t packetCount;
    uint64_t activeStreams[OG_HYSTERIA_MAX_STREAMS];
    uint32_t activeStreamCount;
    int udpFd;
    int pipeRead;
    int pipeWrite;
    OGQUICConnection *quic;
    uint32_t nextSessionId;
    uint16_t nextPacketId;
    uint64_t lastActivity;
    uint64_t nextHop;
    struct sockaddr_storage peerAddress;
    socklen_t peerAddressLength;
    OGHysteriaReassembly reassembly[16];
};

static mach_timebase_info_data_t hysteria_timebase;
static pthread_once_t hysteria_timebaseOnce = PTHREAD_ONCE_INIT;

static void hysteria_init_timebase(void)
{
    mach_timebase_info(&hysteria_timebase);
}

static uint64_t hysteria_now_ms(void)
{
    pthread_once(&hysteria_timebaseOnce, hysteria_init_timebase);
    return (uint64_t)mach_absolute_time() * hysteria_timebase.numer /
           hysteria_timebase.denom / 1000000ULL;
}

static size_t hysteria_varint_encode(uint8_t *out, uint64_t value)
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

static int hysteria_varint_decode(const uint8_t *data, size_t length,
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

static int hysteria_choose_port(const OGHysteriaClientConfig *config)
{
    uint32_t total = 0;
    for (int index = 0; index < config->hopCount && index < 16; index++) {
        uint16_t first = config->hopPorts[index][0];
        uint16_t last = config->hopPorts[index][1];
        if (last < first) continue;
        total += (uint32_t)(last - first) + 1;
    }
    if (total == 0) return config->port;
    uint32_t pick = arc4random() % total;
    for (int index = 0; index < config->hopCount && index < 16; index++) {
        uint16_t first = config->hopPorts[index][0];
        uint16_t last = config->hopPorts[index][1];
        if (last < first) continue;
        uint32_t count = (uint32_t)(last - first) + 1;
        if (pick < count) return first + (int)pick;
        pick -= count;
    }
    return config->port;
}

static int hysteria_open_udp_socket(const char *host, uint16_t port,
                                    struct sockaddr_storage *peer,
                                    socklen_t *peerLength, char *errorText,
                                    size_t errorTextLength)
{
    uint8_t addresses[OG_HYSTERIA_ADDRESS_LIMIT * OG_HYSTERIA_ADDRESS_RECORD_SIZE];
    memset(addresses, 0, sizeof(addresses));
    int count = OGCoreSocketResolve(host, port, 5.0, addresses,
                                    OG_HYSTERIA_ADDRESS_LIMIT, NULL);
    if (count <= 0) {
        snprintf(errorText, errorTextLength, "не удалось найти адрес %s", host);
        return -1;
    }
    int family = OGCoreSocketPreferredFamily(host);
    if (family == 0) family = AF_INET;
    OGCoreSocketOrderAddresses(addresses, count, family);
    for (int index = 0; index < count; index++) {
        uint8_t *record = addresses + index * OG_HYSTERIA_ADDRESS_RECORD_SIZE;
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
        if (length == 0 || length > sizeof(*peer)) {
            close(fd);
            continue;
        }
        memset(peer, 0, sizeof(*peer));
        memcpy(peer, record + 4, length);
        if (connect(fd, (const struct sockaddr *)peer, length) != 0) {
            close(fd);
            continue;
        }
        *peerLength = length;
        return fd;
    }
    snprintf(errorText, errorTextLength, "не удалось открыть UDP-сокет");
    return -1;
}

static int hysteria_has_obfuscation(const OGHysteriaClient *client)
{
    return client->config.obfsPassword[0] != 0;
}

static void hysteria_obfuscate_packet(const OGHysteriaClient *client,
                                      uint8_t *bytes, size_t length,
                                      const uint8_t salt[8])
{
    uint8_t material[264];
    size_t keyLength = strlen(client->config.obfsPassword);
    if (keyLength > 255) keyLength = 255;
    memcpy(material, client->config.obfsPassword, keyLength);
    memcpy(material + keyLength, salt, 8);
    uint8_t hash[32];
    crypto_blake2b(hash, 32, material, keyLength + 8);
    for (size_t index = 0; index < length; index++) {
        bytes[index] ^= hash[index & 31];
    }
    crypto_wipe(material, sizeof(material));
    crypto_wipe(hash, sizeof(hash));
}

static void hysteria_deobfuscate_packet(const OGHysteriaClient *client,
                                        uint8_t *bytes, size_t length,
                                        const uint8_t salt[8])
{
    hysteria_obfuscate_packet(client, bytes, length, salt);
}

static int hysteria_send_quic_packets(OGHysteriaClient *client)
{
    uint8_t packet[OG_HYSTERIA_MAX_DATAGRAM];
    int sentAny = 0;
    for (int guard = 0; guard < 128; guard++) {
        int length = OGQUICConnectionSend(client->quic, packet, sizeof(packet),
                                          hysteria_now_ms());
        if (length <= 0) break;
        if (hysteria_has_obfuscation(client)) {
            uint8_t obfuscated[OG_HYSTERIA_MAX_DATAGRAM + 8];
            uint8_t salt[8];
            for (size_t index = 0; index < 8; index++) salt[index] = (uint8_t)arc4random();
            memcpy(obfuscated + 8, packet, (size_t)length);
            hysteria_obfuscate_packet(client, obfuscated + 8, (size_t)length, salt);
            memcpy(obfuscated, salt, 8);
            OGCoreSocketSend(client->udpFd, obfuscated, (size_t)length + 8);
        } else {
            OGCoreSocketSend(client->udpFd, packet, (size_t)length);
        }
        sentAny = 1;
    }
    return sentAny;
}

static void hysteria_receive_udp(OGHysteriaClient *client)
{
    uint8_t packet[2048];
    for (int guard = 0; guard < 256; guard++) {
        ssize_t length = recv(client->udpFd, packet, sizeof(packet), 0);
        if (length <= 0) break;
        if (hysteria_has_obfuscation(client)) {
            if (length < 9) continue;
            uint8_t salt[8];
            memcpy(salt, packet, 8);
            memmove(packet, packet + 8, (size_t)length - 8);
            hysteria_deobfuscate_packet(client, packet, (size_t)length - 8, salt);
            length -= 8;
        }
        OGQUICConnectionReceive(client->quic, packet, (size_t)length,
                                hysteria_now_ms());
    }
}

static void hysteria_queue_packet(OGHysteriaClient *client, OGHysteriaPacket *packet)
{
    packet->next = NULL;
    if (client->packetTail != NULL) {
        client->packetTail->next = packet;
    } else {
        client->packetHead = packet;
    }
    client->packetTail = packet;
    client->packetCount++;
}

static void hysteria_send_datagrams(OGHysteriaClient *client)
{
    uint32_t maximum = OGQUICDatagramMaximum(client->quic);
    if (maximum > OG_HYSTERIA_MAX_DATAGRAM) maximum = OG_HYSTERIA_MAX_DATAGRAM;
    while (client->packetHead != NULL) {
        OGHysteriaPacket *packet = client->packetHead;
        client->packetHead = packet->next;
        if (client->packetHead == NULL) client->packetTail = NULL;
        if (client->packetCount != 0) client->packetCount--;

        uint8_t header[8 + 8 + 300];
        size_t headerLength = 8;
        header[0] = (uint8_t)(packet->sessionId >> 24);
        header[1] = (uint8_t)(packet->sessionId >> 16);
        header[2] = (uint8_t)(packet->sessionId >> 8);
        header[3] = (uint8_t)packet->sessionId;
        header[4] = (uint8_t)(packet->packetId >> 8);
        header[5] = (uint8_t)packet->packetId;
        size_t addressLength = packet->addressLength;
        if (addressLength > 299) addressLength = 299;
        headerLength += hysteria_varint_encode(header + headerLength, addressLength);
        memcpy(header + headerLength, packet->address, addressLength);
        headerLength += addressLength;

        uint32_t payloadLength = packet->payloadLength;
        if (maximum <= headerLength || maximum - headerLength > 0x40000) {
            free(packet);
            continue;
        }
        uint32_t chunk = maximum - (uint32_t)headerLength;
        uint32_t fragmentCount = 1;
        if (payloadLength != 0) {
            fragmentCount = (payloadLength + chunk - 1) / chunk;
        }
        if (fragmentCount == 0 || fragmentCount > OG_HYSTERIA_MAX_FRAGMENTS) {
            free(packet);
            continue;
        }
        for (uint32_t fragment = 0; fragment < fragmentCount; fragment++) {
            uint8_t datagram[OG_HYSTERIA_MAX_DATAGRAM];
            if (headerLength + chunk > sizeof(datagram)) {
                memcpy(datagram, header, headerLength);
            } else {
                memcpy(datagram, header, headerLength);
            }
            datagram[6] = (uint8_t)fragment;
            datagram[7] = (uint8_t)fragmentCount;
            uint32_t offset = fragment * chunk;
            uint32_t count = payloadLength - offset;
            if (count > chunk) count = chunk;
            if (headerLength + count > sizeof(datagram)) count = (uint32_t)sizeof(datagram) - (uint32_t)headerLength;
            if (payloadLength != 0) memcpy(datagram + headerLength, packet->payload + offset, count);
            OGQUICDatagramSend(client->quic, datagram, headerLength + count);
        }
        free(packet);
    }
}

static int hysteria_split_address(const char *address, char *host, size_t hostCapacity,
                                  uint16_t *port)
{
    if (address == NULL || host == NULL || port == NULL) return 0;
    size_t length = strlen(address);
    if (length == 0 || length >= 300) return 0;
    const char *end = address + length;
    const char *colon = end;
    while (colon > address && colon[-1] != ':') colon--;
    if (colon == address) return 0;
    if (colon[-1] != ':') return 0;
    const char *hostEnd = colon - 1;
    const char *hostStart = address;
    if (address[0] == '[' && hostEnd > address && hostEnd[-1] == ']') {
        hostStart = address + 1;
        hostEnd--;
    }
    size_t hostLength = (size_t)(hostEnd - hostStart);
    if (hostLength == 0 || hostLength >= hostCapacity) return 0;
    memcpy(host, hostStart, hostLength);
    host[hostLength] = 0;
    const char *portText = colon;
    char *endPointer = NULL;
    long value = strtol(portText, &endPointer, 10);
    if (endPointer == portText || *endPointer != 0 || value < 1 || value > 65535) return 0;
    *port = (uint16_t)value;
    return 1;
}

static void hysteria_deliver_capsule(OGHysteriaClient *client, uint32_t sessionId,
                                     const char *address, const uint8_t *payload,
                                     size_t payloadLength)
{
    char host[256];
    uint16_t port = 0;
    if (!hysteria_split_address(address, host, sizeof(host), &port)) return;
    for (OGHysteriaAssociation *association = client->udpAssociations;
         association != NULL; association = association->next) {
        if (association->sessionId != sessionId) continue;
        size_t capacity = 300 + payloadLength;
        uint8_t *datagram = (uint8_t *)malloc(capacity);
        if (datagram == NULL) return;
        int headerLength = OGCoreWriteSOCKSDatagramHeader(datagram, 300, host, port);
        if (headerLength <= 0) {
            free(datagram);
            return;
        }
        if (payloadLength != 0) memcpy(datagram + headerLength, payload, payloadLength);
        send(association->internalFd, datagram, (size_t)headerLength + payloadLength, 0);
        free(datagram);
        return;
    }
}

static void hysteria_reset_reassembly(OGHysteriaReassembly *entry)
{
    for (int index = 0; index < OG_HYSTERIA_MAX_FRAGMENTS; index++) {
        OGQUICBufferFree(&entry->fragments[index]);
        entry->received[index] = 0;
    }
    memset(entry, 0, sizeof(*entry));
}

static void hysteria_receive_datagrams(OGHysteriaClient *client)
{
    uint8_t datagram[2048];
    for (int guard = 0; guard < 256; guard++) {
        size_t length = OGQUICDatagramReceive(client->quic, datagram, sizeof(datagram));
        if (length == 0) break;
        if (length < 9) continue;
        uint32_t sessionId = ((uint32_t)datagram[0] << 24) | ((uint32_t)datagram[1] << 16) |
                             ((uint32_t)datagram[2] << 8) | datagram[3];
        uint16_t packetId = (uint16_t)(((uint16_t)datagram[4] << 8) | datagram[5]);
        uint8_t fragment = datagram[6];
        uint8_t fragmentCount = datagram[7];
        if (fragmentCount == 0 || fragmentCount > OG_HYSTERIA_MAX_FRAGMENTS ||
            fragment >= fragmentCount) continue;
        size_t position = 8;
        uint64_t addressLength = 0;
        if (!hysteria_varint_decode(datagram, length, &position, &addressLength)) continue;
        if (addressLength == 0 || addressLength > 299 ||
            position + addressLength > length) continue;
        const char *address = (const char *)(datagram + position);
        position += (size_t)addressLength;
        const uint8_t *payload = datagram + position;
        size_t payloadLength = length - position;

        OGHysteriaReassembly *entry = NULL;
        OGHysteriaReassembly *empty = NULL;
        OGHysteriaReassembly *oldest = NULL;
        for (int index = 0; index < 16; index++) {
            OGHysteriaReassembly *candidate = &client->reassembly[index];
            if (candidate->active && candidate->sessionId == sessionId &&
                candidate->packetId == packetId &&
                candidate->fragmentCount == fragmentCount) {
                entry = candidate;
                break;
            }
            if (!candidate->active) {
                if (empty == NULL) empty = candidate;
            } else if (oldest == NULL || candidate->startedAt < oldest->startedAt) {
                oldest = candidate;
            }
        }
        if (entry == NULL) {
            entry = empty != NULL ? empty : oldest;
            if (entry == NULL) continue;
            hysteria_reset_reassembly(entry);
            entry->active = 1;
            entry->sessionId = sessionId;
            entry->packetId = packetId;
            entry->fragmentCount = fragmentCount;
            entry->startedAt = hysteria_now_ms();
            if (addressLength >= sizeof(entry->address)) addressLength = sizeof(entry->address) - 1;
            memcpy(entry->address, address, (size_t)addressLength);
            entry->address[addressLength] = 0;
        }
        if (entry->received[fragment]) continue;
        if (entry->receivedCount >= entry->fragmentCount) continue;
        if (OGQUICBufferAppend(&entry->fragments[fragment], payload, payloadLength) == 0) {
            hysteria_reset_reassembly(entry);
            continue;
        }
        entry->received[fragment] = 1;
        entry->receivedCount++;
        if (entry->receivedCount != entry->fragmentCount) continue;
        size_t total = 0;
        for (int index = 0; index < entry->fragmentCount; index++) {
            total += entry->fragments[index].length;
        }
        if (total <= 65536) {
            uint8_t *message = (uint8_t *)malloc(total != 0 ? total : 1);
            if (message != NULL) {
                size_t offset = 0;
                for (int index = 0; index < entry->fragmentCount; index++) {
                    if (entry->fragments[index].length != 0) {
                        memcpy(message + offset, entry->fragments[index].data,
                               entry->fragments[index].length);
                        offset += entry->fragments[index].length;
                    }
                }
                hysteria_deliver_capsule(client, sessionId, entry->address, message, total);
                free(message);
            }
        }
        hysteria_reset_reassembly(entry);
    }
}

static void hysteria_accept_streams(OGHysteriaClient *client)
{
    for (int guard = 0; guard < 32; guard++) {
        int64_t stream = OGQUICStreamAccept(client->quic);
        if (stream < 0) break;
        if (client->activeStreamCount < OG_HYSTERIA_MAX_STREAMS) {
            client->activeStreams[client->activeStreamCount++] = (uint64_t)stream;
        } else {
            OGQUICStreamReset(client->quic, (uint64_t)stream, 259, 0);
        }
    }
    uint8_t buffer[2048];
    uint32_t index = 0;
    while (index < client->activeStreamCount) {
        uint64_t stream = client->activeStreams[index];
        int closed = 0;
        for (int reads = 0; reads < 64; reads++) {
            size_t length = OGQUICStreamRead(client->quic, stream, buffer, sizeof(buffer), &closed);
            if (length == 0) break;
        }
        if (closed || !OGQUICStreamExists(client->quic, stream)) {
            client->activeStreams[index] = client->activeStreams[client->activeStreamCount - 1];
            client->activeStreamCount--;
        } else {
            index++;
        }
    }
}

static int hysteria_auth_field(void *context, const char *name, const char *value)
{
    int **fields = (int **)context;
    if (strcmp(name, ":status") == 0) {
        if (fields[0] != NULL) *fields[0] = atoi(value);
        return 1;
    }
    if (strcasecmp(name, "hysteria-udp") == 0) {
        if (fields[1] != NULL) *fields[1] = strcasecmp(value, "true") == 0;
    }
    return 1;
}

static int hysteria_parse_auth_response(OGQUICBuffer *buffer, int *status, int *udp)
{
    size_t position = 0;
    while (position < buffer->length) {
        size_t frameStart = position;
        uint64_t type = 0;
        uint64_t length = 0;
        if (!hysteria_varint_decode(buffer->data, buffer->length, &position, &type) ||
            !hysteria_varint_decode(buffer->data, buffer->length, &position, &length)) {
            position = frameStart;
            break;
        }
        if (length > 0x10000 || position + length > buffer->length) {
            position = frameStart;
            break;
        }
        if (type == 1) {
            int decodedStatus = 0;
            int decodedUdp = *udp;
            int *fields[2] = { &decodedStatus, &decodedUdp };
            if (!OGQPACKDecode(buffer->data + position, (uint32_t)length,
                               hysteria_auth_field, fields)) {
                return -1;
            }
            if (decodedStatus != 0) {
                *status = decodedStatus;
                *udp = decodedUdp;
                position += (size_t)length;
                OGQUICBufferConsume(buffer, (uint32_t)position);
                return 1;
            }
            *udp = decodedUdp;
        }
        position += (size_t)length;
    }
    if (position != 0) OGQUICBufferConsume(buffer, (uint32_t)position);
    return 0;
}

static int hysteria_send_auth_request(OGHysteriaClient *client, uint64_t stream)
{
    uint8_t block[1024];
    memset(block, 0, sizeof(block));
    size_t position = 2;
    position += (size_t)OGQPACKInteger(block + position, 0xC0, 6, 0x14);
    position += (size_t)OGQPACKInteger(block + position, 0xC0, 6, 0x17);
    position += OGQPACKNameReference(block + position, 0, "hysteria");
    position += OGQPACKNameReference(block + position, 1, "/auth");
    position += OGQPACKLiteral(block + position, "hysteria-auth", client->config.password);
    position += OGQPACKLiteral(block + position, "hysteria-cc-rx", "0");
    uint8_t padding[64];
    size_t paddingLength = 16 + (arc4random() % 48);
    for (size_t index = 0; index < paddingLength; index++) {
        padding[index] = (uint8_t)('a' + (arc4random() % 26));
    }
    padding[paddingLength] = 0;
    position += OGQPACKLiteral(block + position, "hysteria-padding", (const char *)padding);
    if (position > 900) return 0;

    uint8_t frame[1024];
    size_t frameLength = 0;
    frame[frameLength++] = 0x01;
    frameLength += hysteria_varint_encode(frame + frameLength, position);
    memcpy(frame + frameLength, block, position);
    frameLength += position;
    return OGQUICStreamWrite(client->quic, stream, frame, (uint32_t)frameLength, 0) ==
           (int)frameLength;
}

static void hysteria_finish_stream(OGHysteriaClient *client, OGHysteriaStream *stream,
                                   int keepResult)
{
    if (stream->stream != UINT64_MAX &&
        OGQUICStreamExists(client->quic, stream->stream)) {
        if (!(stream->remoteClosed && stream->finSent)) {
            OGQUICStreamReset(client->quic, stream->stream, 256, 0);
        }
    }
    if (stream->fd >= 0) close(stream->fd);
    stream->fd = -1;
    OGHysteriaStream **link = &client->tcpStreams;
    while (*link != NULL && *link != stream) link = &(*link)->next;
    if (*link == stream) *link = stream->next;
    stream->next = NULL;
    OGQUICBufferFree(&stream->sendBuffer);
    OGQUICBufferFree(&stream->headerBuffer);
    OGQUICBufferFree(&stream->responseBuffer);
    if (stream->state != 2 || !keepResult) stream->result = 0;
    stream->done = 1;
    pthread_cond_broadcast(&client->cond);
}

static int hysteria_parse_tcp_response(OGHysteriaStream *stream)
{
    OGQUICBuffer *buffer = &stream->headerBuffer;
    if (buffer->length < 2) return 0;
    if (buffer->data[0] != 0) return -1;
    size_t position = 1;
    uint64_t messageLength = 0;
    uint64_t paddingLength = 0;
    if (!hysteria_varint_decode(buffer->data, buffer->length, &position, &messageLength)) {
        return 0;
    }
    if (messageLength > 0x10000 || position + messageLength > buffer->length) return 0;
    position += (size_t)messageLength;
    if (!hysteria_varint_decode(buffer->data, buffer->length, &position, &paddingLength)) {
        return 0;
    }
    if (paddingLength > 0x10000 || position + paddingLength > buffer->length) return 0;
    position += (size_t)paddingLength;
    size_t remaining = buffer->length - position;
    if (remaining != 0 &&
        OGQUICBufferAppend(&stream->responseBuffer, buffer->data + position, remaining) == 0) {
        return -1;
    }
    OGQUICBufferFree(buffer);
    stream->state = 2;
    stream->result = 1;
    return 1;
}

static void hysteria_service_stream(OGHysteriaClient *client, OGHysteriaStream *stream,
                                    int readable)
{
    if (stream->state == 0) {
        uint64_t opened = OGQUICStreamOpen(client->quic, 1);
        if (opened == UINT64_MAX || (int64_t)opened < 0) {
            hysteria_finish_stream(client, stream, 0);
            return;
        }
        stream->stream = opened;
        stream->state = 1;
    }
    if (stream->state == 0) return;

    uint8_t buffer[16384];
    if (readable && !stream->readClosed && stream->sendBuffer.length < 0x40000) {
        ssize_t length = recv(stream->fd, buffer, sizeof(buffer), 0);
        if (length > 0) {
            if (OGQUICBufferAppend(&stream->sendBuffer, buffer, (size_t)length) == 0) {
                hysteria_finish_stream(client, stream, 0);
                return;
            }
        } else if (length == 0 ||
                   (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
            stream->readClosed = 1;
        }
    }
    if (stream->sendBuffer.length != 0) {
        int written = OGQUICStreamWrite(client->quic, stream->stream,
                                        stream->sendBuffer.data,
                                        stream->sendBuffer.length, 0);
        if (written > 0) {
            OGQUICBufferConsume(&stream->sendBuffer, (uint32_t)written);
        }
    }
    if (stream->readClosed && stream->sendBuffer.length == 0 && !stream->finSent) {
        if (OGQUICStreamWrite(client->quic, stream->stream, NULL, 0, 1) == 0 &&
            OGQUICStreamExists(client->quic, stream->stream)) {
            stream->finSent = 1;
        }
    }

    int closed = 0;
    for (int guard = 0; guard < 32; guard++) {
        uint8_t response[16384];
        size_t length = OGQUICStreamRead(client->quic, stream->stream, response,
                                         sizeof(response), &closed);
        if (length != 0) {
            OGQUICBuffer *destination = stream->state == 1 ? &stream->headerBuffer
                                                           : &stream->responseBuffer;
            if (OGQUICBufferAppend(destination, response, length) == 0) {
                hysteria_finish_stream(client, stream, 0);
                return;
            }
        }
        if (closed) stream->remoteClosed = 1;
        if (length == 0) break;
        if (stream->state == 1) {
            int parsed = hysteria_parse_tcp_response(stream);
            if (parsed < 0) {
                hysteria_finish_stream(client, stream, 0);
                return;
            }
            if (parsed > 0) continue;
        }
    }

    if (stream->state == 1) {
        uint64_t elapsed = hysteria_now_ms() - stream->startedAt;
        if (stream->remoteClosed || elapsed >= 15001) {
            hysteria_finish_stream(client, stream, 0);
            return;
        }
    }

    while (stream->responseBuffer.length != 0) {
        ssize_t written = OGCoreSocketSend(stream->fd, stream->responseBuffer.data,
                                           stream->responseBuffer.length);
        if (written > 0) {
            OGQUICBufferConsume(&stream->responseBuffer, (uint32_t)written);
            continue;
        }
        if (written < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR)) {
            break;
        }
        hysteria_finish_stream(client, stream, 0);
        return;
    }

    if (stream->remoteClosed && stream->responseBuffer.length == 0 && !stream->shutdownWrite) {
        shutdown(stream->fd, SHUT_WR);
        stream->shutdownWrite = 1;
    }
    int alive = ((stream->shutdownWrite == 0 || stream->readClosed == 0) ||
                 stream->finSent == 0) &&
                OGQUICStreamExists(client->quic, stream->stream);
    if (!alive) {
        hysteria_finish_stream(client, stream, stream->state == 2 && stream->result != 0);
    }
}

static void hysteria_service_streams(OGHysteriaClient *client)
{
    OGHysteriaStream *stream = client->tcpStreams;
    while (stream != NULL) {
        OGHysteriaStream *next = stream->next;
        hysteria_service_stream(client, stream, 0);
        stream = next;
    }
}

static int hysteria_hop_if_needed(OGHysteriaClient *client, uint64_t now)
{
    if (client->config.hopCount <= 0) return 0;
    if (now < client->nextHop) return 0;
    int port = hysteria_choose_port(&client->config);
    if (port > 0 && port <= 65535) {
        if (client->peerAddress.ss_family == AF_INET) {
            struct sockaddr_in *address = (struct sockaddr_in *)&client->peerAddress;
            address->sin_port = htons((uint16_t)port);
        } else if (client->peerAddress.ss_family == AF_INET6) {
            struct sockaddr_in6 *address = (struct sockaddr_in6 *)&client->peerAddress;
            address->sin6_port = htons((uint16_t)port);
        }
        connect(client->udpFd, (const struct sockaddr *)&client->peerAddress,
                client->peerAddressLength);
    }
    int interval = client->config.hopInterval > 0 ? client->config.hopInterval : 30000;
    client->nextHop = now + (uint64_t)interval;
    return 1;
}

static int hysteria_open_streams(OGHysteriaClient *client, uint64_t *requestStream)
{
    uint8_t settings[3] = { 0x00, 0x04, 0x00 };
    uint64_t control = OGQUICStreamOpen(client->quic, 0);
    uint64_t request = OGQUICStreamOpen(client->quic, 1);
    if (control == UINT64_MAX || request == UINT64_MAX ||
        (int64_t)control < 0 || (int64_t)request < 0) {
        return 0;
    }
    if (OGQUICStreamWrite(client->quic, control, settings, sizeof(settings), 0) !=
        (int)sizeof(settings)) {
        return 0;
    }
    *requestStream = request;
    return 1;
}

static void *hysteria_worker(void *argument)
{
    OGHysteriaClient *client = (OGHysteriaClient *)argument;
    struct pollfd *pollfds = NULL;
    size_t pollCapacity = 0;
    pthread_mutex_lock(&client->lock);
    while (!client->closed) {
        uint64_t now = hysteria_now_ms();
        hysteria_hop_if_needed(client, now);
        hysteria_send_datagrams(client);
        hysteria_receive_datagrams(client);
        hysteria_accept_streams(client);
        hysteria_service_streams(client);
        hysteria_send_quic_packets(client);

        int hasStreams = client->tcpStreams != NULL || client->udpAssociations != NULL;
        if (OGQUICConnectionState(client->quic) == 2 ||
            (!hasStreams && now - client->lastActivity > OG_HYSTERIA_IDLE_TIMEOUT_MS)) {
            if (OGQUICConnectionState(client->quic) != 2) {
                OGQUICConnectionClose(client->quic, 256, 0, "");
                hysteria_send_quic_packets(client);
            }
            break;
        }
        if (hasStreams) {
            client->lastActivity = now;
        }

        size_t count = 2;
        for (OGHysteriaStream *stream = client->tcpStreams; stream != NULL; stream = stream->next) {
            count++;
        }
        if (count > pollCapacity) {
            struct pollfd *grown = (struct pollfd *)realloc(pollfds, count * sizeof(*pollfds));
            if (grown == NULL) {
                client->connected = 0;
                break;
            }
            pollfds = grown;
            pollCapacity = count;
        }
        memset(pollfds, 0, count * sizeof(*pollfds));
        pollfds[0].fd = client->udpFd;
        pollfds[0].events = POLLIN;
        pollfds[1].fd = client->pipeRead;
        pollfds[1].events = POLLIN;
        size_t pollIndex = 2;
        for (OGHysteriaStream *stream = client->tcpStreams; stream != NULL;
             stream = stream->next, pollIndex++) {
            pollfds[pollIndex].fd = stream->fd;
            short events = 0;
            if (!stream->readClosed && stream->sendBuffer.length < 0x40000) events |= POLLIN;
            if (stream->responseBuffer.length != 0) events |= POLLOUT;
            pollfds[pollIndex].events = events;
        }

        pthread_mutex_unlock(&client->lock);
        int ready = poll(pollfds, (nfds_t)count, 100);
        pthread_mutex_lock(&client->lock);
        if (ready > 0 && (pollfds[0].revents & POLLIN)) {
            hysteria_receive_udp(client);
        }
        if (ready > 0 && (pollfds[1].revents & POLLIN)) {
            char discard[64];
            while (read(client->pipeRead, discard, sizeof(discard)) > 0) {}
        }
        if (ready > 0) {
            for (size_t index = 2; index < count; index++) {
                if (pollfds[index].revents == 0) continue;
                int fd = pollfds[index].fd;
                OGHysteriaStream *stream = client->tcpStreams;
                while (stream != NULL && stream->fd != fd) stream = stream->next;
                if (stream == NULL) continue;
                hysteria_service_stream(client, stream, (pollfds[index].revents & POLLIN) != 0);
            }
        }
        OGQUICConnectionHandleTimeout(client->quic, hysteria_now_ms());
    }
    client->connected = 0;
    if (client->quic != NULL) {
        if (OGQUICConnectionState(client->quic) != 2) {
            OGQUICConnectionClose(client->quic, 256, 0, "");
            hysteria_send_quic_packets(client);
        }
    }
    while (client->tcpStreams != NULL) {
        hysteria_finish_stream(client, client->tcpStreams, 0);
    }
    for (OGHysteriaAssociation *association = client->udpAssociations;
         association != NULL; association = association->next) {
        if (association->internalFd >= 0) shutdown(association->internalFd, SHUT_RDWR);
    }
    pthread_cond_broadcast(&client->cond);
    pthread_mutex_unlock(&client->lock);
    free(pollfds);
    OGHysteriaClientRelease(client);
    return NULL;
}

static void hysteria_destroy(OGHysteriaClient *client)
{
    if (client == NULL) return;
    for (int index = 0; index < 16; index++) {
        hysteria_reset_reassembly(&client->reassembly[index]);
    }
    while (client->packetHead != NULL) {
        OGHysteriaPacket *packet = client->packetHead;
        client->packetHead = packet->next;
        free(packet);
    }
    while (client->tcpStreams != NULL) {
        OGHysteriaStream *stream = client->tcpStreams;
        client->tcpStreams = stream->next;
        if (stream->fd >= 0) close(stream->fd);
        OGQUICBufferFree(&stream->sendBuffer);
        OGQUICBufferFree(&stream->headerBuffer);
        OGQUICBufferFree(&stream->responseBuffer);
        free(stream);
    }
    if (client->quic != NULL) OGQUICConnectionDestroy(client->quic);
    if (client->udpFd >= 0) close(client->udpFd);
    if (client->pipeRead >= 0) close(client->pipeRead);
    if (client->pipeWrite >= 0) close(client->pipeWrite);
    free(client->caPem);
    pthread_cond_destroy(&client->cond);
    pthread_mutex_destroy(&client->lock);
    crypto_wipe(client, sizeof(*client));
    free(client);
}

static void hysteria_fill_certificate_info(OGHysteriaClient *client, int *info)
{
    if (info == NULL) return;
    memset(info, 0, 10 * sizeof(int));
    if (client != NULL && client->quic != NULL) {
        info[0] = OGQUICConnectionPeerCertificateHash(client->quic,
                                                      (uint8_t *)(info + 2)) ? 1 : 0;
        info[1] = OGQUICConnectionCertificateChanged(client->quic) ? 1 : 0;
    }
}

OGHysteriaClient *OGHysteriaClientCreate(const OGHysteriaClientConfig *config,
                                         int *certificateInfo,
                                         char *errorText, size_t errorTextLength)
{
    if (errorText != NULL && errorTextLength != 0) errorText[0] = 0;
    if (config == NULL || errorText == NULL || errorTextLength == 0) return NULL;
    OGHysteriaClient *client = (OGHysteriaClient *)calloc(1, sizeof(*client));
    if (client == NULL) {
        snprintf(errorText, errorTextLength, "не хватает памяти");
        return NULL;
    }
    client->udpFd = -1;
    client->pipeRead = -1;
    client->pipeWrite = -1;
    client->refcount = 1;
    memcpy(&client->config, config, sizeof(client->config));
    if (config->caPem != NULL) {
        size_t length = strlen(config->caPem) + 1;
        client->caPem = (char *)malloc(length);
        if (client->caPem != NULL) memcpy(client->caPem, config->caPem, length);
    }
    if (pthread_mutex_init(&client->lock, NULL) != 0) {
        snprintf(errorText, errorTextLength, "не удалось создать блокировку");
        if (client->caPem != NULL) free(client->caPem);
        free(client);
        return NULL;
    }
    if (pthread_cond_init(&client->cond, NULL) != 0) {
        snprintf(errorText, errorTextLength, "не удалось создать блокировку");
        pthread_mutex_destroy(&client->lock);
        if (client->caPem != NULL) free(client->caPem);
        free(client);
        return NULL;
    }
    int descriptors[2] = { -1, -1 };
    if (pipe(descriptors) != 0) {
        snprintf(errorText, errorTextLength, "pipe() failed");
        hysteria_fill_certificate_info(client, certificateInfo);
        hysteria_destroy(client);
        return NULL;
    }
    client->pipeRead = descriptors[0];
    client->pipeWrite = descriptors[1];
    fcntl(client->pipeRead, F_SETFL, fcntl(client->pipeRead, F_GETFL, 0) | O_NONBLOCK);
    fcntl(client->pipeWrite, F_SETFL, fcntl(client->pipeWrite, F_GETFL, 0) | O_NONBLOCK);

    uint16_t port = (uint16_t)hysteria_choose_port(config);
    client->udpFd = hysteria_open_udp_socket(config->host, port,
                                            &client->peerAddress,
                                            &client->peerAddressLength,
                                            errorText, errorTextLength);
    if (client->udpFd < 0) {
        hysteria_fill_certificate_info(client, certificateInfo);
        hysteria_destroy(client);
        return NULL;
    }
    client->nextSessionId = arc4random();

    OGQUICConfig quicConfig;
    memset(&quicConfig, 0, sizeof(quicConfig));
    quicConfig.server_name = config->sni[0] != 0 ? config->sni : config->host;
    quicConfig.alpn = "h3";
    quicConfig.skip_certificate_verification = config->allowInsecure != 0;
    quicConfig.certificate_sha256 = config->pinnedValid ? config->pinned : NULL;
    quicConfig.certificate_sha256_last = config->rememberedValid ? config->remembered : NULL;
    quicConfig.ca_pem = client->caPem;
    quicConfig.idle_timeout_ms = 30000;
    quicConfig.handshake_timeout_ms = 10000;
    quicConfig.enable_datagrams = 1;
    client->quic = OGQUICConnectionCreate(&quicConfig, hysteria_now_ms());
    if (client->quic == NULL) {
        snprintf(errorText, errorTextLength, "не удалось создать QUIC-соединение");
        hysteria_fill_certificate_info(client, certificateInfo);
        hysteria_destroy(client);
        return NULL;
    }
    uint64_t deadline = hysteria_now_ms() + 10000;
    while (OGQUICConnectionState(client->quic) == 0 && hysteria_now_ms() < deadline) {
        hysteria_send_quic_packets(client);
        hysteria_receive_udp(client);
        OGQUICConnectionHandleTimeout(client->quic, hysteria_now_ms());
        usleep(5000);
    }
    if (OGQUICConnectionState(client->quic) != 1) {
        const char *message = OGQUICConnectionError(client->quic);
        snprintf(errorText, errorTextLength, "%s",
                 (message != NULL && message[0] != 0) ? message :
                 "сервер не ответил на QUIC-рукопожатие");
        hysteria_fill_certificate_info(client, certificateInfo);
        hysteria_destroy(client);
        return NULL;
    }
    OGCoreSocketRememberFamily(config->host, client->peerAddress.ss_family);

    uint64_t requestStream = UINT64_MAX;
    if (!hysteria_open_streams(client, &requestStream)) {
        snprintf(errorText, errorTextLength, "не удалось открыть потоки HTTP/3");
        hysteria_fill_certificate_info(client, certificateInfo);
        hysteria_destroy(client);
        return NULL;
    }
    if (!hysteria_send_auth_request(client, requestStream)) {
        snprintf(errorText, errorTextLength, "не удалось отправить запрос авторизации");
        hysteria_fill_certificate_info(client, certificateInfo);
        hysteria_destroy(client);
        return NULL;
    }

    int status = 0;
    int udp = 0;
    int authResult = 0;
    OGQUICBuffer authBuffer;
    memset(&authBuffer, 0, sizeof(authBuffer));
    deadline = hysteria_now_ms() + 10000;
    while (hysteria_now_ms() < deadline) {
        if (OGQUICConnectionState(client->quic) != 1) break;
        if (client->packetHead != NULL) hysteria_send_datagrams(client);
        hysteria_send_quic_packets(client);
        hysteria_receive_udp(client);
        hysteria_accept_streams(client);
        hysteria_receive_datagrams(client);
        int closed = 0;
        for (int guard = 0; guard < 32; guard++) {
            uint8_t response[4096];
            size_t length = OGQUICStreamRead(client->quic, requestStream,
                                             response, sizeof(response), &closed);
            if (length != 0) {
                if (OGQUICBufferAppend(&authBuffer, response, length) == 0) {
                    authResult = -1;
                    break;
                }
            }
            if (closed || length == 0) break;
        }
        if (authResult < 0) break;
        authResult = hysteria_parse_auth_response(&authBuffer, &status, &udp);
        if (authResult != 0) break;
        OGQUICConnectionHandleTimeout(client->quic, hysteria_now_ms());
        usleep(5000);
    }
    OGQUICBufferFree(&authBuffer);
    if (authResult < 1 || status != 233) {
        const char *message = OGQUICConnectionError(client->quic);
        if (message != NULL && message[0] != 0) {
            snprintf(errorText, errorTextLength, "%s", message);
        } else if (status != 0) {
            snprintf(errorText, errorTextLength, "сервер отклонил авторизацию (HTTP %d)", status);
        } else {
            snprintf(errorText, errorTextLength, "сервер не ответил на авторизацию");
        }
        hysteria_fill_certificate_info(client, certificateInfo);
        hysteria_destroy(client);
        return NULL;
    }
    client->udpEnabled = udp != 0;
    if (client->activeStreamCount < OG_HYSTERIA_MAX_STREAMS) {
        client->activeStreams[client->activeStreamCount++] = requestStream;
    }
    client->connected = 1;
    client->lastActivity = hysteria_now_ms();
    int interval = config->hopInterval > 0 ? config->hopInterval : 30000;
    client->nextHop = client->lastActivity + (uint64_t)interval;
    hysteria_send_quic_packets(client);
    client->refcount++;
    pthread_attr_t attribute;
    pthread_attr_init(&attribute);
    pthread_attr_setdetachstate(&attribute, PTHREAD_CREATE_DETACHED);
    pthread_t thread;
    int created = pthread_create(&thread, &attribute, hysteria_worker, client);
    pthread_attr_destroy(&attribute);
    if (created != 0) {
        client->refcount--;
        snprintf(errorText, errorTextLength, "pthread_create() failed");
        hysteria_fill_certificate_info(client, certificateInfo);
        hysteria_destroy(client);
        return NULL;
    }
    hysteria_fill_certificate_info(client, certificateInfo);
    return client;
}

void OGHysteriaClientRetain(OGHysteriaClient *client)
{
    if (client == NULL) return;
    pthread_mutex_lock(&client->lock);
    client->refcount++;
    pthread_mutex_unlock(&client->lock);
}

void OGHysteriaClientRelease(OGHysteriaClient *client)
{
    if (client == NULL) return;
    pthread_mutex_lock(&client->lock);
    if (client->refcount != 0) client->refcount--;
    uint32_t remaining = client->refcount;
    pthread_mutex_unlock(&client->lock);
    if (remaining == 0) hysteria_destroy(client);
}

void OGHysteriaClientClose(OGHysteriaClient *client)
{
    if (client == NULL) return;
    pthread_mutex_lock(&client->lock);
    client->closed = 1;
    char wake = 1;
    if (client->pipeWrite >= 0) write(client->pipeWrite, &wake, 1);
    pthread_mutex_unlock(&client->lock);
}

int OGHysteriaClientAlive(OGHysteriaClient *client)
{
    if (client == NULL) return 0;
    pthread_mutex_lock(&client->lock);
    int alive = client->connected != 0 && client->closed == 0;
    pthread_mutex_unlock(&client->lock);
    return alive;
}

void *OGHysteriaTCPStart(OGHysteriaClient *client, int fd, const char *host,
                         int port, const void *bytes, size_t length)
{
    if (client == NULL || host == NULL || fd < 0) return NULL;
    char address[300];
    const char *format = strchr(host, ':') != NULL ? "[%s]:%u" : "%s:%u";
    int addressLength = snprintf(address, sizeof(address), format, host, (unsigned int)port);
    if (addressLength < 1 || addressLength >= (int)sizeof(address)) return NULL;
    size_t addressSize = strlen(address);

    OGHysteriaStream *stream = (OGHysteriaStream *)calloc(1, sizeof(*stream));
    if (stream == NULL) return NULL;
    stream->fd = fd;
    stream->stream = UINT64_MAX;
    stream->startedAt = hysteria_now_ms();
    stream->client = client;

    size_t paddingLength = 0x20 + (arc4random() & 0x1F);
    size_t capacity = 2 + 2 + addressSize + 2 + paddingLength + length;
    uint8_t *request = (uint8_t *)malloc(capacity);
    if (request == NULL) {
        free(stream);
        return NULL;
    }
    size_t position = 0;
    position += hysteria_varint_encode(request + position, 0x401);
    position += hysteria_varint_encode(request + position, addressSize);
    memcpy(request + position, address, addressSize);
    position += addressSize;
    position += hysteria_varint_encode(request + position, paddingLength);
    for (size_t index = 0; index < paddingLength; index++) {
        request[position + index] = (uint8_t)(0x20 + (arc4random() % 0x5F));
    }
    position += paddingLength;
    if (length != 0) memcpy(request + position, bytes, length);
    position += length;
    if (OGQUICBufferAppend(&stream->sendBuffer, request, position) == 0) {
        free(request);
        free(stream);
        return NULL;
    }
    free(request);

    int flags = fcntl(fd, F_GETFL, 0);
    if (flags < 0 || fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0) {
        OGQUICBufferFree(&stream->sendBuffer);
        free(stream);
        return NULL;
    }
    pthread_mutex_lock(&client->lock);
    if (client->connected == 0 || client->closed != 0) {
        pthread_mutex_unlock(&client->lock);
        OGQUICBufferFree(&stream->sendBuffer);
        free(stream);
        return NULL;
    }
    client->refcount++;
    stream->next = client->tcpStreams;
    client->tcpStreams = stream;
    char wake = 1;
    if (client->pipeWrite >= 0) write(client->pipeWrite, &wake, 1);
    pthread_mutex_unlock(&client->lock);
    return stream;
}

int OGHysteriaTCPWait(void *streamPointer)
{
    if (streamPointer == NULL) return 0;
    OGHysteriaStream *stream = (OGHysteriaStream *)streamPointer;
    OGHysteriaClient *client = stream->client;
    if (client == NULL) return 0;
    pthread_mutex_lock(&client->lock);
    while (stream->done == 0) pthread_cond_wait(&client->cond, &client->lock);
    int result = stream->result;
    pthread_mutex_unlock(&client->lock);
    free(stream);
    OGHysteriaClientRelease(client);
    return result;
}

void *OGHysteriaUDPOpen(OGHysteriaClient *client)
{
    if (client == NULL) return NULL;
    OGHysteriaAssociation *association = (OGHysteriaAssociation *)calloc(1, sizeof(*association));
    if (association == NULL) return NULL;
    int descriptors[2] = { -1, -1 };
    if (socketpair(AF_UNIX, SOCK_DGRAM, 0, descriptors) != 0) {
        free(association);
        return NULL;
    }
    int flags = fcntl(descriptors[0], F_GETFL, 0);
    if (flags >= 0) fcntl(descriptors[0], F_SETFL, flags | O_NONBLOCK);
    OGCoreSocketPrepare(descriptors[0]);
    association->client = client;
    association->internalFd = descriptors[0];
    association->descriptorFd = descriptors[1];
    pthread_mutex_lock(&client->lock);
    if (client->connected == 0 || client->closed != 0 || client->udpEnabled == 0) {
        pthread_mutex_unlock(&client->lock);
        close(descriptors[0]);
        close(descriptors[1]);
        free(association);
        return NULL;
    }
    client->refcount++;
    client->nextSessionId++;
    association->sessionId = client->nextSessionId;
    association->next = client->udpAssociations;
    client->udpAssociations = association;
    pthread_mutex_unlock(&client->lock);
    return association;
}

int OGHysteriaUDPDescriptor(void *associationPointer)
{
    if (associationPointer == NULL) return -1;
    OGHysteriaAssociation *association = (OGHysteriaAssociation *)associationPointer;
    return association->descriptorFd;
}

int OGHysteriaUDPSend(void *associationPointer, const char *host, int port,
                      const void *bytes, size_t length)
{
    if (associationPointer == NULL || host == NULL || length > 65536) return 0;
    OGHysteriaAssociation *association = (OGHysteriaAssociation *)associationPointer;
    OGHysteriaClient *client = association->client;
    if (client == NULL) return 0;
    char address[300];
    const char *format = strchr(host, ':') != NULL ? "[%s]:%u" : "%s:%u";
    int addressLength = snprintf(address, sizeof(address), format, host, (unsigned int)port);
    if (addressLength < 1 || addressLength >= (int)sizeof(address)) return 0;
    OGHysteriaPacket *packet = (OGHysteriaPacket *)malloc(sizeof(OGHysteriaPacket) + length);
    if (packet == NULL) return 0;
    memset(packet, 0, sizeof(*packet));
    packet->sessionId = association->sessionId;
    packet->addressLength = (uint32_t)addressLength;
    packet->payloadLength = (uint32_t)length;
    memcpy(packet->address, address, (size_t)addressLength);
    if (length != 0) memcpy(packet->payload, bytes, length);
    pthread_mutex_lock(&client->lock);
    if (client->connected == 0 || client->closed != 0 || client->packetCount >= OG_HYSTERIA_MAX_QUEUE) {
        pthread_mutex_unlock(&client->lock);
        free(packet);
        return 0;
    }
    packet->packetId = client->nextPacketId++;
    hysteria_queue_packet(client, packet);
    char wake = 1;
    if (client->pipeWrite >= 0) write(client->pipeWrite, &wake, 1);
    pthread_mutex_unlock(&client->lock);
    return 1;
}

void OGHysteriaUDPClose(void *associationPointer)
{
    if (associationPointer == NULL) return;
    OGHysteriaAssociation *association = (OGHysteriaAssociation *)associationPointer;
    OGHysteriaClient *client = association->client;
    if (client == NULL) {
        close(association->internalFd);
        close(association->descriptorFd);
        free(association);
        return;
    }
    pthread_mutex_lock(&client->lock);
    OGHysteriaAssociation **link = &client->udpAssociations;
    while (*link != NULL && *link != association) link = &(*link)->next;
    if (*link == association) *link = association->next;
    close(association->internalFd);
    pthread_mutex_unlock(&client->lock);
    close(association->descriptorFd);
    free(association);
    OGHysteriaClientRelease(client);
}
