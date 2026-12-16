#import "VLESSSession.h"
#import "VLESSProtocol.h"
#import "VLESSReality.h"
#import "VLESSVision.h"
#import "VLESSEncoding.h"
#import "OGCoreSupport.h"

#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>
#include <openssl/ssl.h>
#include <openssl/err.h>
#include <openssl/pem.h>
#include <openssl/x509v3.h>
#include <openssl/sha.h>
#import "OGCoreTLSRoots.h"
#import "../submodules/MtProtoKit/MTProtoKit/MTOnegramCoreTLSRoots.h"
#import "OGCoreSocket.h"
#import "OGProxy.h"
#import "OGShadowsocks.h"
#import "VLEncryption.h"
#import "VLTransport.h"
#import "VLMux.h"
#import "VLXUDP.h"
#import "OGHysteriaClient.h"
#import "VLESSCertificateTrust.h"
#import "OGCoreTLS.h"

static NSMutableDictionary *gVLLESSSessionHysteriaClients;

typedef struct {
    int      fd;
    int      kind;
    SSL     *ssl;
    SSL_CTX *ctx;
    VLReality real;
    VLVision vision;
    void    *tls;
    void    *encryption;
    void    *encryptionClient;
    int      flag2;
    uint64_t streamId;
    void    *transport;
    char     selectedALPN[16];
    void    *codec;
    struct {
        void    *buffer;
        unsigned length;
        unsigned capacity;
    } httpState;
    char     sharedFlag;
    char    *upgradeRequest;
    char     upgradeAccept[32];
    char     earlyDataHeader[64];
    unsigned earlyDataLength;
    int      upgradeState;
    char     websocket;
    int      httpStatus;
    int      heartbeatPeriod;
    uint8_t *wsBuffer;
    size_t   wsBufferLength;
    size_t   wsBufferOffset;
    size_t   wsBufferCapacity;
} VLLink;

static int VLConnectTCP(NSString *host, uint16_t port, NSTimeInterval timeout) {
    struct addrinfo hints, *addresses = NULL;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    char service[8];
    snprintf(service, sizeof(service), "%u", port);
    if (getaddrinfo([host UTF8String], service, &hints, &addresses) != 0) return -1;
    NSTimeInterval deadline = [NSDate timeIntervalSinceReferenceDate] + timeout;
    int connected = -1;
    for (struct addrinfo *address = addresses; address; address = address->ai_next) {
        NSTimeInterval remaining = deadline - [NSDate timeIntervalSinceReferenceDate];
        if (remaining <= 0) break;
        int fd = socket(address->ai_family, address->ai_socktype, address->ai_protocol);
        if (fd < 0) continue;
        if (OGCoreSocketPrepare(fd) < 0 || fd >= FD_SETSIZE) { close(fd); continue; }
        int flags = fcntl(fd, F_GETFL, 0);
        if (flags < 0 || fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0) { close(fd); continue; }
        int yes = 1;
        setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, sizeof(yes));
        int result = connect(fd, address->ai_addr, address->ai_addrlen);
        BOOL ready = result == 0;
        while (!ready && result < 0 && errno == EINPROGRESS) {
            remaining = deadline - [NSDate timeIntervalSinceReferenceDate];
            if (remaining <= 0) break;
            fd_set writable;
            FD_ZERO(&writable); FD_SET(fd, &writable);
            struct timeval wait = {(time_t)remaining, (suseconds_t)((remaining - (time_t)remaining) * 1e6)};
            int count = select(fd + 1, NULL, &writable, NULL, &wait);
            if (count < 0 && errno == EINTR) { errno = EINPROGRESS; continue; }
            if (count > 0) {
                int error = 0;
                socklen_t length = sizeof(error);
                ready = getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &length) == 0 && error == 0;
            }
            break;
        }
        if (!ready || fcntl(fd, F_SETFL, flags) < 0) { close(fd); continue; }
        struct timeval ioTimeout = {(time_t)timeout, (suseconds_t)((timeout - (time_t)timeout) * 1e6)};
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &ioTimeout, sizeof(ioTimeout));
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &ioTimeout, sizeof(ioTimeout));
        connected = fd;
        break;
    }
    freeaddrinfo(addresses);
    return connected;
}

static void VLLinkClose(VLLink *link) {
    if (link->codec) {
        OGProxyCodecDestroy((OGProxyCodec *)link->codec);
        link->codec = NULL;
    }
    if (link->encryption) {
        VLEncryptionClose((VLEncryption *)link->encryption);
        link->encryption = NULL;
    }
    if (link->encryptionClient) {
        VLEncryptionClientRelease((VLEncryptionClient *)link->encryptionClient);
        link->encryptionClient = NULL;
    }
    if (link->transport) {
        VLTransportDestroy((VLTransport *)link->transport);
        link->transport = NULL;
    }
    if (link->tls) {
        OGCoreTLSClose((OGCoreTLS *)link->tls);
        link->tls = NULL;
    }
    if (link->httpState.buffer) {
        free(link->httpState.buffer);
        link->httpState.buffer = NULL;
        link->httpState.length = 0;
        link->httpState.capacity = 0;
    }
    if (link->kind == 2) {
        vlRealityClose(&link->real);
    } else if (link->ssl) { SSL_shutdown(link->ssl); SSL_free(link->ssl); link->ssl = NULL; }
    if (link->ctx) { SSL_CTX_free(link->ctx); link->ctx = NULL; }
    if (link->upgradeRequest) { free(link->upgradeRequest); link->upgradeRequest = NULL; }
    if (link->wsBuffer) { free(link->wsBuffer); link->wsBuffer = NULL; }
    if (link->fd >= 0) { close(link->fd); link->fd = -1; }
}

static BOOL VLLinkWriteRaw(VLLink *link, const uint8_t *bytes, size_t length);

static size_t VLVisionFrame(VLVision *v, const uint8_t *content, size_t contentLen,
                            uint8_t *out, size_t outCap) {
    size_t padLen = (size_t)(arc4random() & 0xff);
    size_t need = (v->uuidSent ? 0 : 16) + 5 + contentLen + padLen;
    if (need > outCap) {
        if ((v->uuidSent ? 0 : 16) + 5 + contentLen > outCap) return 0;
        padLen = outCap - ((v->uuidSent ? 0 : 16) + 5 + contentLen);
    }
    size_t n = 0;
    if (!v->uuidSent) { memcpy(out, v->uuid, 16); n = 16; v->uuidSent = 1; }
    out[n++] = 1;
    out[n++] = (uint8_t)(contentLen >> 8);
    out[n++] = (uint8_t)contentLen;
    out[n++] = (uint8_t)(padLen >> 8);
    out[n++] = (uint8_t)padLen;
    if (contentLen) { memcpy(out + n, content, contentLen); n += contentLen; }
    for (size_t i = 0; i < padLen; i++) out[n++] = (uint8_t)(arc4random() & 0xff);
    v->padOut = 0;
    return n;
}

static BOOL VLLinkWrite(VLLink *link, const uint8_t *bytes, size_t length) {
    if (link->vision.active && link->vision.padOut) {
        uint8_t frame[20480];
        size_t chunk = length > 16384 ? 16384 : length;
        size_t n = VLVisionFrame(&link->vision, bytes, chunk, frame, sizeof(frame));
        if (!n || !VLLinkWriteRaw(link, frame, n)) return NO;
        if (chunk == length) return YES;
        return VLLinkWriteRaw(link, bytes + chunk, length - chunk);
    }
    return VLLinkWriteRaw(link, bytes, length);
}

static BOOL VLLinkWriteSocketRaw(VLLink *link, const uint8_t *bytes, size_t length) {
    if (link->tls) {
        return OGCoreTLSWrite((OGCoreTLS *)link->tls, bytes, length) != 0;
    }
    if (link->kind == 2) return vlRealityWrite(&link->real, bytes, length) != 0;
    if (link->kind == 0) {
        size_t sent = 0;
        while (sent < length) {
            ssize_t n = OGCoreSocketSend(link->fd, bytes + sent, length - sent);
            if (n > 0) { sent += (size_t)n; continue; }
            if (n < 0 && errno == EINTR) continue;
            return NO;
        }
        return YES;
    }
    size_t sent = 0;
    while (sent < length) {
        if (link->ssl) {
            int n = SSL_write(link->ssl, bytes + sent, (int)(length - sent));
            if (n > 0) { sent += (size_t)n; continue; }
            int err = SSL_get_error(link->ssl, n);
            if (err == SSL_ERROR_WANT_WRITE || err == SSL_ERROR_WANT_READ) continue;
            return NO;
        } else {
            ssize_t n = OGCoreSocketSend(link->fd, bytes + sent, length - sent);
            if (n > 0) { sent += (size_t)n; continue; }
            if (n < 0 && errno == EINTR) continue;
            return NO;
        }
    }
    return YES;
}

static BOOL VLLinkWriteTransport(VLLink *link, const uint8_t *bytes, size_t length) {
    if (!link->websocket) return VLLinkWriteSocketRaw(link, bytes, length);
    size_t offset = 0;
    while (offset < length) {
        size_t chunk = length - offset;
        if (chunk > 16384) chunk = 16384;
        uint8_t header[14];
        size_t headerLength = 2;
        header[0] = 0x82;
        if (chunk <= 125) {
            header[1] = (uint8_t)(0x80 | chunk);
        } else if (chunk <= 65535) {
            header[1] = 0x80 | 126;
            header[2] = (uint8_t)(chunk >> 8);
            header[3] = (uint8_t)chunk;
            headerLength = 4;
        } else {
            header[1] = 0x80 | 127;
            for (int i = 0; i < 8; i++) header[2 + i] = (uint8_t)((uint64_t)chunk >> (56 - 8 * i));
            headerLength = 10;
        }
        uint8_t mask[4];
        uint32_t r = arc4random();
        memcpy(mask, &r, 4);
        memcpy(header + headerLength, mask, 4);
        headerLength += 4;
        uint8_t *payload = malloc(chunk);
        if (!payload) return NO;
        for (size_t i = 0; i < chunk; i++) payload[i] = bytes[offset + i] ^ mask[i & 3];
        BOOL ok = VLLinkWriteSocketRaw(link, header, headerLength) &&
                  VLLinkWriteSocketRaw(link, payload, chunk);
        free(payload);
        if (!ok) return NO;
        offset += chunk;
    }
    return YES;
}

static BOOL VLLinkWriteCore(VLLink *link, const uint8_t *bytes, size_t length) {
    if (link->encryption) {
        return VLEncryptionWrite((VLEncryption *)link->encryption, bytes,
                                 (unsigned int)length) != 0;
    }
    if (link->transport != NULL) {
        return VLTransportWrite((VLTransport *)link->transport, bytes, length) != 0;
    }
    return VLLinkWriteTransport(link, bytes, length);
}

static BOOL VLLinkWriteRaw(VLLink *link, const uint8_t *bytes, size_t length) {
    if (link->codec) {
        OGProxyBuffer output;
        memset(&output, 0, sizeof(output));
        if (!OGProxyCodecEncode((OGProxyCodec *)link->codec, bytes, length, &output)) {
            OGProxyBufferFree(&output);
            return NO;
        }
        BOOL result = VLLinkWriteCore(link, output.bytes, output.length);
        OGProxyBufferFree(&output);
        return result;
    }
    return VLLinkWriteCore(link, bytes, length);
}

static ssize_t VLLinkReadRaw(VLLink *link, uint8_t *bytes, size_t capacity);

#define VL_AGAIN (-2)

static ssize_t VLLinkReadSocketRaw(VLLink *link, uint8_t *bytes, size_t capacity);

static ssize_t VLLinkRead(VLLink *link, uint8_t *bytes, size_t capacity) {
    if (link->vision.directIn)
        return VLLinkReadRaw(link, bytes, capacity);
    for (;;) {
        if (link->vision.directIn) return VLLinkReadRaw(link, bytes, capacity);
        ssize_t n = VLLinkReadRaw(link, bytes, capacity);
        if (n <= 0 || !link->vision.active ||
            !link->vision.headerDone || link->vision.inDone) return n;
        ssize_t kept = VLVisionUnpad(&link->vision, bytes, (size_t)n);
        if (kept) return kept;
    }
}

static ssize_t VLLinkAfterVLESSHeader(VLLink *link, uint8_t *body, size_t length) {
    if (!link->vision.active || link->vision.headerDone) return length;
    link->vision.headerDone = 1;
    if (!length) return 0;
    return VLVisionUnpad(&link->vision, body, length);
}

static ssize_t VLLinkReadSocketRaw(VLLink *link, uint8_t *bytes, size_t capacity) {
    if (link->tls) {
        ssize_t received = OGCoreTLSRead((OGCoreTLS *)link->tls, bytes, capacity);
        return received == -2 ? VL_AGAIN : received;
    }
    if (link->kind == 2) return vlRealityRead(&link->real, bytes, capacity);
    if (link->kind == 0) return recv(link->fd, bytes, capacity, 0);
    if (link->ssl) {
        int n = SSL_read(link->ssl, bytes, (int)capacity);
        if (n > 0) return n;
        int err = SSL_get_error(link->ssl, n);
        if (err == SSL_ERROR_WANT_READ || err == SSL_ERROR_WANT_WRITE) return VL_AGAIN;
        if (err == SSL_ERROR_ZERO_RETURN) return 0;
        return -1;
    }
    return recv(link->fd, bytes, capacity, 0);
}

static ssize_t VLLinkReadExact(VLLink *link, uint8_t *bytes, size_t length) {
    size_t got = 0;
    while (got < length) {
        ssize_t n = VLLinkReadSocketRaw(link, bytes + got, length - got);
        if (n == VL_AGAIN) {
            fd_set readable;
            FD_ZERO(&readable);
            FD_SET(link->fd, &readable);
            struct timeval wait = {1, 0};
            int ready = select(link->fd + 1, &readable, NULL, NULL, &wait);
            if (ready < 0 && errno != EINTR) return -1;
            continue;
        }
        if (n < 0) { if (errno == EINTR) continue; return -1; }
        if (n == 0) return got ? (ssize_t)got : 0;
        got += (size_t)n;
    }
    return (ssize_t)got;
}

static ssize_t VLLinkReadTransport(VLLink *link, uint8_t *bytes, size_t capacity) {
    if (!link->websocket) return VLLinkReadSocketRaw(link, bytes, capacity);
    for (;;) {
        if (link->wsBufferOffset < link->wsBufferLength) {
            size_t available = link->wsBufferLength - link->wsBufferOffset;
            size_t take = available < capacity ? available : capacity;
            memcpy(bytes, link->wsBuffer + link->wsBufferOffset, take);
            link->wsBufferOffset += take;
            if (link->wsBufferOffset == link->wsBufferLength) {
                link->wsBufferOffset = 0;
                link->wsBufferLength = 0;
            }
            return (ssize_t)take;
        }
        uint8_t header[2];
        if (VLLinkReadExact(link, header, 2) != 2) return -1;
        int opcode = header[0] & 0x0f;
        int masked = (header[1] & 0x80) != 0;
        uint64_t length = header[1] & 0x7f;
        if (length == 126) {
            uint8_t ext[2];
            if (VLLinkReadExact(link, ext, 2) != 2) return -1;
            length = ((uint64_t)ext[0] << 8) | ext[1];
        } else if (length == 127) {
            uint8_t ext[8];
            if (VLLinkReadExact(link, ext, 8) != 8) return -1;
            length = 0;
            for (int i = 0; i < 8; i++) length = (length << 8) | ext[i];
        }
        if (length > 16 * 1024 * 1024) return -1;
        uint8_t mask[4] = {0,0,0,0};
        if (masked && VLLinkReadExact(link, mask, 4) != 4) return -1;
        uint8_t *payload = length ? malloc((size_t)length) : NULL;
        if (length && !payload) return -1;
        if (length && VLLinkReadExact(link, payload, (size_t)length) != (ssize_t)length) {
            free(payload);
            return -1;
        }
        if (masked) for (size_t i = 0; i < (size_t)length; i++) payload[i] ^= mask[i & 3];
        if (opcode == 0x8) { free(payload); return 0; }
        if (opcode == 0x9) {
            uint8_t control[2 + 4 + (length <= 125 ? (size_t)length : 0)];
            size_t controlLength = 0;
            control[controlLength++] = 0x8a;
            size_t echoed = length <= 125 ? (size_t)length : 0;
            control[controlLength++] = (uint8_t)(0x80 | echoed);
            uint32_t r = arc4random();
            uint8_t m[4]; memcpy(m, &r, 4);
            memcpy(control + controlLength, m, 4);
            controlLength += 4;
            for (size_t i = 0; i < echoed; i++) control[controlLength++] = payload[i] ^ m[i & 3];
            VLLinkWriteSocketRaw(link, control, controlLength);
            free(payload);
            continue;
        }
        if (opcode == 0xa) { free(payload); continue; }
        if (opcode != 0x0 && opcode != 0x1 && opcode != 0x2) { free(payload); continue; }
        if (!length) { free(payload); continue; }
        size_t take = (size_t)length < capacity ? (size_t)length : capacity;
        memcpy(bytes, payload, take);
        if ((size_t)length > take) {
            size_t remaining = (size_t)length - take;
            if (remaining > link->wsBufferCapacity) {
                uint8_t *grown = realloc(link->wsBuffer, remaining);
                if (!grown) { free(payload); return -1; }
                link->wsBuffer = grown;
                link->wsBufferCapacity = remaining;
            }
            memcpy(link->wsBuffer, payload + take, remaining);
            link->wsBufferLength = remaining;
            link->wsBufferOffset = 0;
        }
        free(payload);
        return (ssize_t)take;
    }
}

static ssize_t VLLinkReadCore(VLLink *link, uint8_t *bytes, size_t capacity) {
    if (link->encryption) {
        return (ssize_t)VLEncryptionRead((VLEncryption *)link->encryption, bytes,
                                         (unsigned int)capacity);
    }
    if (link->transport != NULL) {
        return (ssize_t)VLTransportRead((VLTransport *)link->transport, bytes,
                                        capacity);
    }
    return VLLinkReadTransport(link, bytes, capacity);
}

static ssize_t VLLinkReadRaw(VLLink *link, uint8_t *bytes, size_t capacity) {
    if (link->codec) {
        OGProxyBuffer *output = (OGProxyBuffer *)&link->httpState;
        if (output->length == 0) {
            uint8_t temporary[4096];
            ssize_t received = VLLinkReadCore(link, temporary, sizeof(temporary));
            if (received <= 0) return received;
            if (!OGProxyCodecDecode((OGProxyCodec *)link->codec, temporary,
                                    (size_t)received, output)) return -1;
            if (output->length == 0) return VL_AGAIN;
        }
        size_t take = output->length < capacity ? output->length : capacity;
        memcpy(bytes, output->bytes, take);
        OGProxyBufferConsume(output, (unsigned int)take);
        return (ssize_t)take;
    }
    return VLLinkReadCore(link, bytes, capacity);
}

static int VLLinkEncryptionRead(void *context, void *buffer, unsigned int capacity) {
    VLLink *link = (VLLink *)context;
    ssize_t received;
    if (link->transport != NULL)
        received = (ssize_t)VLTransportRead((VLTransport *)link->transport, buffer,
                                            capacity);
    else
        received = VLLinkReadTransport(link, buffer, capacity);
    if (received == VL_AGAIN || received == -2) return -2;
    if (received < 0) return -1;
    return (int)received;
}

static int VLLinkEncryptionWrite(void *context, const void *buffer, unsigned int length) {
    VLLink *link = (VLLink *)context;
    if (link->transport != NULL)
        return VLTransportWrite((VLTransport *)link->transport, buffer, length) != 0;
    return VLLinkWriteTransport(link, buffer, length) ? 1 : 0;
}

typedef struct {
    VLLink link;
    int var1;
    void *var2;
    char var3[256];
    uint16_t var4;
    char var5;
    char var6;
    char var7;
    char var8;
    char *var9;
    unsigned int var10;
} VLFlow;

typedef struct {
    char var0[256];
    uint16_t var1;
    char var2;
} VLIdentity;

typedef struct {
    void *var0;
    void (*var1)(void);
    void (*var2)(void);
    void (*var3)(void);
    void (*var4)(void);
    void (*var5)(void);
} VLStream;

@interface VLESSSession ()
- (void)setFailure:(NSString *)failure;
- (void)setUpgradeFailure:(VLLink *)link;
- (BOOL)watchLink:(VLLink *)link;
- (void)armVision:(VLLink *)link;
- (int)openSharedLink:(VLLink *)link vision:(BOOL)vision failure:(int *)failure;
- (BOOL)openCarrier:(VLLink *)link timeout:(NSTimeInterval)timeout vision:(BOOL)vision failure:(int *)failure;
- (BOOL)secureLink:(VLLink *)link failure:(int *)failure;
- (BOOL)openLink:(VLLink *)link timeout:(NSTimeInterval)timeout vision:(BOOL)vision shared:(BOOL)shared failure:(int *)failure;
- (void)noteClosingLink:(VLLink *)link;
- (BOOL)upgradeLink:(VLLink *)link;
- (BOOL)openStream:(VLLink *)link timeout:(NSTimeInterval)timeout vision:(BOOL)vision alpn:(NSArray *)alpn failure:(int *)failure;
- (BOOL)openUploadStream:(VLStream *)stream http11:(char *)http11;
- (BOOL)openSecondaryStream:(VLStream *)stream;
- (BOOL)attachTransportToLink:(VLLink *)link download:(VLESSConfig *)download;
- (int)dialSharedStream:(VLStream *)stream download:(BOOL)download;
- (BOOL)sendProxyHeaderOn:(VLLink *)link host:(NSString *)host port:(uint16_t)port command:(int)command payload:(const uint8_t *)payload length:(size_t)length;
- (BOOL)sendHeaderOn:(VLLink *)link host:(NSString *)host port:(uint16_t)port command:(int)command payload:(const uint8_t *)payload length:(size_t)length;
- (OGHysteriaClient *)hysteriaClient;
- (int)probeHysteriaThroughHost:(NSString *)host port:(uint16_t)port timeout:(NSTimeInterval)timeout latencyMillis:(int *)latencyMillis;
- (BOOL)relayHysteriaClient:(int)clientFd host:(NSString *)host port:(uint16_t)port okReply:(NSData *)okReply initialData:(NSData *)initialData;
- (void)relayHysteriaAssociation:(int)fd;
- (void)relayClient:(int)clientFd overLink:(VLLink *)link forwarded:(char *)forwarded delivered:(char *)delivered;
- (BOOL)openDatagramSocketForFlow:(VLFlow *)flow;
- (VLFlow *)datagramFlowFor:(const VLIdentity *)identity flows:(VLFlow *)flows retryAt:(double *)retryAt;
- (BOOL)sendConeDatagram:(const uint8_t *)bytes length:(size_t)length to:(const VLIdentity *)to identity:(const char *)identity flow:(VLFlow *)flow;
- (BOOL)sendDatagram:(const uint8_t *)bytes length:(size_t)length to:(const VLIdentity *)to identity:(const char *)identity flow:(VLFlow *)flow;
- (BOOL)receiveSocketDatagramsForFlow:(VLFlow *)flow socket:(int)socket client:(const struct sockaddr_in *)client scratch:(uint8_t *)scratch;
- (BOOL)receiveDatagramsForFlow:(VLFlow *)flow socket:(int)socket client:(const struct sockaddr_in *)client scratch:(uint8_t *)scratch;
- (BOOL)deliverConeDatagramsForFlow:(VLFlow *)flow from:(uint64_t)from socket:(int)socket client:(const struct sockaddr_in *)client scratch:(uint8_t *)scratch;
- (void)closeDatagramFlow:(VLFlow *)flow;
- (void)relayUDPAssociation:(int)fd;
@end


static int VLLinkPendingAny(VLLink *link) {
    if (link == NULL) return 0;
    if (link->encryption != NULL &&
        VLEncryptionPending((VLEncryption *)link->encryption) != 0) return 1;
    if (link->transport != NULL &&
        VLTransportPending((VLTransport *)link->transport) != 0) return 1;
    if (link->tls != NULL && OGCoreTLSPending((OGCoreTLS *)link->tls) != 0) return 1;
    if (link->ssl != NULL && SSL_pending(link->ssl) > 0) return 1;
    if (link->kind == 2 && vlRealityPending(&link->real) > 0) return 1;
    if (link->websocket && link->wsBufferOffset < link->wsBufferLength) return 1;
    return 0;
}

static int VLStreamReadCallback(void *context, void *buffer, size_t capacity) {
    VLLink *link = (VLLink *)context;
    ssize_t received = VLLinkReadTransport(link, (uint8_t *)buffer, capacity);
    if (received == VL_AGAIN) return -2;
    if (received < 0) return -1;
    return (int)received;
}

static int VLStreamWriteCallback(void *context, const void *buffer, size_t length) {
    VLLink *link = (VLLink *)context;
    return VLLinkWriteTransport(link, (const uint8_t *)buffer, length) ? 1 : 0;
}

static int VLStreamPendingCallback(void *context) {
    VLLink *link = (VLLink *)context;
    if (link->tls != NULL && OGCoreTLSPending((OGCoreTLS *)link->tls) != 0) return 1;
    if (link->ssl != NULL && SSL_pending(link->ssl) > 0) return 1;
    if (link->kind == 2 && vlRealityPending(&link->real) > 0) return 1;
    if (link->websocket && link->wsBufferOffset < link->wsBufferLength) return 1;
    return 0;
}

static int VLStreamDescriptorCallback(void *context) {
    VLLink *link = (VLLink *)context;
    return link->fd;
}

static void VLStreamCloseCallback(void *context) {
    VLLink *link = (VLLink *)context;
    if (link == NULL) return;
    VLLinkClose(link);
    free(link);
}

static void VLLinkFillH2Callbacks(VLLink *link, OGCoreH2Callbacks *callbacks) {
    memset(callbacks, 0, sizeof(*callbacks));
    callbacks->context = link;
    callbacks->read = VLStreamReadCallback;
    callbacks->write = VLStreamWriteCallback;
    callbacks->pending = VLStreamPendingCallback;
    callbacks->descriptor = VLStreamDescriptorCallback;
    callbacks->close = NULL;
}

static void VLStreamSetLink(VLStream *stream, VLLink *link) {
    stream->var0 = link;
    stream->var1 = (void (*)(void))VLStreamReadCallback;
    stream->var2 = (void (*)(void))VLStreamWriteCallback;
    stream->var3 = (void (*)(void))VLStreamPendingCallback;
    stream->var4 = (void (*)(void))VLStreamDescriptorCallback;
    stream->var5 = (void (*)(void))VLStreamCloseCallback;
}

static int VLESSSessionSplitBuilder(void *context, OGCoreH2Callbacks *callbacks) {
    VLESSSession *session = (VLESSSession *)context;
    VLStream stream;
    memset(&stream, 0, sizeof(stream));
    if (![session openSecondaryStream:&stream]) return 0;
    VLLink *link = (VLLink *)stream.var0;
    VLLinkFillH2Callbacks(link, callbacks);
    callbacks->close = VLStreamCloseCallback;
    return 1;
}

static int VLESSSessionMuxBuilder(void *context, int download, OGCoreH2Callbacks *callbacks) {
    VLESSSession *session = (VLESSSession *)context;
    VLStream stream;
    memset(&stream, 0, sizeof(stream));
    int result = [session dialSharedStream:&stream download:download != 0];
    if (result <= 0) return result < 0 ? -1 : 0;
    VLLink *link = (VLLink *)stream.var0;
    VLLinkFillH2Callbacks(link, callbacks);
    callbacks->close = VLStreamCloseCallback;
    return 1;
}

static BOOL VLConfigOpenUsesHTTP11(VLESSConfig *config, const char *selectedALPN) {
    BOOL selectedHTTP11 = NO;
    NSArray *alpn = config.alpn;
    if (alpn.count == 1 && [[alpn objectAtIndex:0] isEqualToString:@"http/1.1"])
        selectedHTTP11 = YES;
    if (config.security == VLSecurityNone) return YES;
    if (config.security == VLSecurityTLS)
        return selectedHTTP11 || strcmp(selectedALPN ?: "", "h2") != 0;
    return NO;
}

static void VLTransportOptionsToMuxLimits(const VLTransportOptions *options,
                                          VLMuxLimits *limits) {
    VLMuxDefaultLimits(limits);
    if (options->var34.var0.var1 >= options->var34.var0.var0 &&
        options->var34.var0.var1 > 0) {
        limits->maxConcurrencyLow = options->var34.var0.var0;
        limits->maxConcurrencyHigh = options->var34.var0.var1;
    }
    if (options->var34.var1.var1 >= options->var34.var1.var0 &&
        options->var34.var1.var1 > 0) {
        limits->maxConnectionsLow = options->var34.var1.var0;
        limits->maxConnectionsHigh = options->var34.var1.var1;
    }
    if (options->var34.var2.var1 >= options->var34.var2.var0 &&
        options->var34.var2.var1 > 0) {
        limits->maxReuseLow = options->var34.var2.var0;
        limits->maxReuseHigh = options->var34.var2.var1;
    }
    if (options->var34.var3.var1 >= options->var34.var3.var0 &&
        options->var34.var3.var1 > 0) {
        limits->maxRequestsLow = options->var34.var3.var0;
        limits->maxRequestsHigh = options->var34.var3.var1;
    }
    if (options->var34.var4.var1 >= options->var34.var4.var0 &&
        options->var34.var4.var1 > 0) {
        limits->maxReusableLow = options->var34.var4.var0;
        limits->maxReusableHigh = options->var34.var4.var1;
    }
    if (options->var34.var5 >= 1) limits->keepAlivePeriod = options->var34.var5;
    if (options->var34.var6 >= 1) limits->keepAliveTimeout = options->var34.var6;
    if (options->var34.var7 != 0) limits->permitWithoutStream = options->var34.var7;
    if (options->var34.var8 != 0) limits->initialWindow = (int)options->var34.var8;
}

static void VLStreamToH2Callbacks(VLStream *stream, OGCoreH2Callbacks *callbacks) {
    memset(callbacks, 0, sizeof(*callbacks));
    callbacks->context = stream->var0;
    callbacks->read = (int (*)(void *, void *, size_t))stream->var1;
    callbacks->write = (int (*)(void *, const void *, size_t))stream->var2;
    callbacks->pending = (int (*)(void *))stream->var3;
    callbacks->descriptor = (int (*)(void *))stream->var4;
    callbacks->close = (void (*)(void *))stream->var5;
}

static ssize_t VLProxyRead(void *context, void *bytes, size_t size) {
    VLLink *link = (VLLink *)context;
    return VLLinkReadRaw(link, (uint8_t *)bytes, size);
}

static int VLProxyWrite(void *context, const void *bytes, size_t length) {
    VLLink *link = (VLLink *)context;
    return VLLinkWriteRaw(link, (const uint8_t *)bytes, length) ? 1 : 0;
}

static int VLProxyReady(void *context) {
    VLLink *link = (VLLink *)context;
    if (link->encryption != NULL &&
        VLEncryptionPending((VLEncryption *)link->encryption) != 0) return 1;
    if (link->transport != NULL &&
        VLTransportPending((VLTransport *)link->transport) != 0) return 1;
    if (link->tls != NULL && OGCoreTLSPending((OGCoreTLS *)link->tls) != 0) return 1;
    if (link->ssl != NULL && SSL_pending(link->ssl) > 0) return 1;
    if (link->kind == 2 && vlRealityPending(&link->real) > 0) return 1;
    if (link->websocket && link->wsBufferOffset < link->wsBufferLength) return 1;
    return 0;
}

static int VLProxyDescriptor(void *context) {
    VLLink *link = (VLLink *)context;
    if (link->transport != NULL)
        return VLTransportDescriptor((VLTransport *)link->transport);
    return link->fd;
}

static const char *VLHysteriaTrustPEM(void) {
    static char *pem;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *bundle = [NSString stringWithFormat:@"%s%s",
                            MTOnegramCoreTLSRoots, OGCoreTLSRoots];
        pem = strdup([bundle UTF8String] ?: "");
    });
    return pem != NULL ? pem : "";
}

static NSString *VLHysteriaErrorMessage(const char *errorText) {
    NSString *message = errorText != NULL
        ? [NSString stringWithUTF8String:errorText] : nil;
    if (message.length == 0) return @"Сервер не ответил";
    NSString *head = [[message substringToIndex:1] uppercaseString];
    return [head stringByAppendingString:[message substringFromIndex:1]];
}

static NSString *VLHysteriaCertificateText(const int *info) {
    const uint8_t *hash = (const uint8_t *)(info + 2);
    NSMutableString *text = [NSMutableString stringWithCapacity:64];
    for (int i = 0; i < 32; i++) [text appendFormat:@"%02x", hash[i]];
    return text;
}

static int VLConnectUDP(NSString *host, uint16_t port) {
    if (host.length == 0) return -1;
    struct addrinfo hints;
    struct addrinfo *addresses = NULL;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_DGRAM;
    char service[8];
    snprintf(service, sizeof(service), "%u", (unsigned)port);
    if (getaddrinfo([host UTF8String], service, &hints, &addresses) != 0)
        return -1;
    int result = -1;
    for (struct addrinfo *address = addresses; address != NULL; address = address->ai_next) {
        int fd = socket(address->ai_family, address->ai_socktype, address->ai_protocol);
        if (fd < 0 || fd >= 1024) { if (fd >= 0) close(fd); continue; }
        int flags = fcntl(fd, F_GETFL, 0);
        if (flags < 0 || OGCoreSocketPrepare(fd) < 0 ||
            fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0 ||
            connect(fd, address->ai_addr, address->ai_addrlen) != 0) {
            close(fd);
            continue;
        }
        result = fd;
        break;
    }
    freeaddrinfo(addresses);
    return result;
}

static BOOL VLXUDPAddressText(const VLXUDPAddress *address, char *text, size_t capacity) {
    if (address == NULL || text == NULL || capacity == 0) return NO;
    if (address->type == 1)
        return inet_ntop(AF_INET, address->address, text, (socklen_t)capacity) != NULL;
    if (address->type == 3)
        return inet_ntop(AF_INET6, address->address, text, (socklen_t)capacity) != NULL;
    if (address->type == 2) {
        size_t length = strnlen((const char *)address->domain, sizeof(address->domain));
        if (length == 0 || length >= capacity) return NO;
        memcpy(text, address->domain, length);
        text[length] = 0;
        return YES;
    }
    return NO;
}

static void *VLTLSTrust(void) {
    static void *trust;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        const char *roots[2] = {MTOnegramCoreTLSRoots, OGCoreTLSRoots};
        trust = OGCoreTLSTrustCreate(roots, 2);
    });
    return trust;
}

static BOOL VLLinkReadUntilMarker(VLLink *link, char *buffer, size_t capacity, size_t *outLength, const char *marker) {
    size_t length = 0;
    size_t markerLength = strlen(marker);
    while (length + 1 < capacity) {
        ssize_t n = VLLinkReadSocketRaw(link, (uint8_t *)buffer + length, capacity - 1 - length);
        if (n == VL_AGAIN) {
            fd_set readable;
            FD_ZERO(&readable);
            FD_SET(link->fd, &readable);
            struct timeval wait = {5, 0};
            int ready = select(link->fd + 1, &readable, NULL, NULL, &wait);
            if (ready <= 0) break;
            continue;
        }
        if (n <= 0) break;
        length += (size_t)n;
        buffer[length] = 0;
        if (length >= markerLength && strstr(buffer, marker) != NULL) {
            if (outLength) *outLength = length;
            return YES;
        }
    }
    if (outLength) *outLength = length;
    return NO;
}

@implementation VLESSSession {
    VLESSConfig *_config;
    NSLock *_socketLock;
    int _socketControl;
    BOOL _cancelled;
    NSString *_lastFailure;
    int _dialFailure;
    BOOL _staleResumption;
    NSArray *_requestedALPN;
}

- (instancetype)initWithConfig:(VLESSConfig *)config {
    self = [super init];
    if (self) {
        _config = [config retain];
        _socketLock = [[NSLock alloc] init];
        _socketControl = -1;
    }
    return self;
}

- (VLESSConfig *)config { return _config; }

- (void)dealloc {
    if (_socketControl >= 0) close(_socketControl);
    [_lastFailure release];
    [_requestedALPN release];
    [_socketLock release];
    [_config release];
    [super dealloc];
}

- (NSString *)lastFailure {
    @synchronized (self) { return [[_lastFailure retain] autorelease]; }
}

- (void)setFailure:(NSString *)failure {
    @synchronized (self) {
        if (_lastFailure != failure) {
            [_lastFailure release];
            _lastFailure = [failure copy];
        }
    }
}

- (void)cancel {
    [_socketLock lock];
    _cancelled = YES;
    if (_socketControl >= 0) shutdown(_socketControl, SHUT_RDWR);
    [_socketLock unlock];
}


+ (NSString *)descriptionForConnectFailure:(int)failure {
    switch (failure) {
        case 1: return @"DNS: адрес сервера не найден";
        case 2: return @"DNS: не удалось узнать адрес сервера";
        case 3: return @"TCP: сервер отклонил подключение";
        case 4: return @"TCP: сервер недоступен из этой сети";
        case 5: return @"TCP: сервер не ответил";
        case 7: return @"DNS: сервер имён не ответил";
        default: return @"TCP: не удалось подключиться";
    }
}

- (NSString *)protocolName {
    switch (self->_config.protocol) {
        case 1: return @"Trojan";
        case 2: return @"VMess";
        case 3: return @"Shadowsocks";
        case 4: return @"SOCKS5";
        case 5: return @"HTTP-прокси";
        default: return @"VLESS";
    }
}

- (NSString *)upgradeName {
    return self->_config.transport == VLTransportWS ? @"WebSocket" : @"HTTPUpgrade";
}

- (void)setUpgradeFailure:(VLLink *)link {
    int status = link->httpStatus;
    NSString *name = [self upgradeName];
    NSString *message;
    if (status == 404) message = [NSString stringWithFormat:@"%@: путь не найден (HTTP 404)", name];
    else if (status < 1 || status == 101) {
        message = status <= -1
            ? [NSString stringWithFormat:@"%@: неверный ответ сервера", name]
            : [NSString stringWithFormat:@"%@: сервер не ответил на подключение", name];
    } else {
        message = [NSString stringWithFormat:@"%@: сервер ответил HTTP %d", name, status];
    }
    [self setFailure:message];
}

- (BOOL)isCancelled {
    [_socketLock lock];
    BOOL cancelled = _cancelled;
    [_socketLock unlock];
    return cancelled;
}

- (BOOL)watchLink:(VLLink *)link {
    [_socketLock lock];
    int control = OGCoreSocketDuplicate(link->fd);
    if (_socketControl >= 0) close(_socketControl);
    _socketControl = control;
    BOOL ok = !_cancelled && control >= 0;
    [_socketLock unlock];
    return ok;
}

- (void)noteClosingLink:(VLLink *)link {
    if (link->encryption != NULL &&
        VLEncryptionStale((VLEncryption *)link->encryption) != 0)
        _staleResumption = YES;
}

- (void)armVision:(VLLink *)link {
    if (![self->_config usesVision]) return;
    if (VLParseUUID([self->_config.uuid UTF8String], link->vision.uuid) == VLESSOk) {
        link->vision.active = 1;
        link->vision.padOut = 1;
    }
}

- (NSArray *)offeredALPN:(NSArray *)alpn {
    if (alpn.count != 0) return alpn;
    if (self->_config.transport == VLTransportWS || self->_config.transport == VLTransportHTTPUpgrade)
        return [NSArray arrayWithObject:@"http/1.1"];
    if (self->_config.alpn.count != 0) return self->_config.alpn;
    if (self->_config.transport == VLTransportGRPC)
        return [NSArray arrayWithObject:@"h2"];
    if (self->_config.transport == VLTransportXHTTP)
        return [NSArray arrayWithObjects:@"h2", @"http/1.1", nil];
    return nil;
}

- (BOOL)usesDatagramSocket {
    return self->_config.protocol == 3 || self->_config.protocol == 4;
}

- (int)openSharedLink:(VLLink *)link vision:(BOOL)vision failure:(int *)failure {
    VLESSConfig *downloadConfig = [self->_config downloadConfig];
    NSString *identity = [self->_config connectionIdentity];
    NSString *downloadIdentity = [downloadConfig connectionIdentity];
    if (![self->_config usesHTTPTransport]) return -1;
    if (![self->_config isSupported]) return -1;
    if (self->_config.transport != VLTransportGRPC) {
        if (self->_config.transport != VLTransportXHTTP) return -1;
        if (self->_config.security != VLSecurityReality) {
            if (self->_config.security != VLSecurityTLS) return -1;
            if (self->_config.alpn.count == 1 &&
                [[self->_config.alpn objectAtIndex:0] isEqualToString:@"http/1.1"])
                return -1;
        }
    }
    if (downloadConfig != nil) {
        if (downloadConfig.transport != VLTransportGRPC) {
            if (downloadConfig.transport != VLTransportXHTTP) return -1;
            if (downloadConfig.security != VLSecurityReality) {
                if (downloadConfig.security != VLSecurityTLS) return -1;
                if (downloadConfig.alpn.count == 1 &&
                    [[downloadConfig.alpn objectAtIndex:0] isEqualToString:@"http/1.1"])
                    return -1;
            }
        }
        if (identity == nil || downloadIdentity == nil) return -1;
    } else if (identity == nil) {
        return -1;
    }

    VLTransportOptions uploadOptions;
    VLTransportOptions downloadOptions;
    memset(&uploadOptions, 0, sizeof(uploadOptions));
    memset(&downloadOptions, 0, sizeof(downloadOptions));
    if (![self->_config fillTransportOptions:&uploadOptions]) return -1;
    if (downloadConfig != nil && ![downloadConfig fillTransportOptions:&downloadOptions])
        return -1;
    VLMuxLimits uploadLimits;
    VLMuxLimits downloadLimits;
    VLTransportOptionsToMuxLimits(&uploadOptions, &uploadLimits);
    if (downloadConfig != nil)
        VLTransportOptionsToMuxLimits(&downloadOptions, &downloadLimits);

    VLMuxPool *uploadPool = VLMuxPoolShared([identity UTF8String], &uploadLimits);
    VLMuxPool *downloadPool = downloadConfig != nil
        ? VLMuxPoolShared([downloadIdentity UTF8String], &downloadLimits) : NULL;
    if (uploadPool == NULL || (downloadConfig != nil && downloadPool == NULL) ||
        VLMuxPoolClassic(uploadPool) != 0 ||
        (downloadPool != NULL && VLMuxPoolClassic(downloadPool) != 0)) {
        VLMuxPoolRelease(uploadPool);
        VLMuxPoolRelease(downloadPool);
        return -1;
    }

    memset(link, 0, sizeof(*link));
    link->fd = -1;
    _dialFailure = 3;
    int transportFailure = 0;
    VLTransport *transport = VLTransportCreatePooled(&uploadOptions,
        downloadConfig != nil ? &downloadOptions : NULL,
        uploadPool, downloadPool, VLESSSessionMuxBuilder, self, &transportFailure);
    link->transport = transport;
    if (transport == NULL && transportFailure != 0) {
        VLMuxPool *fallbackUpload = VLMuxPoolShared([identity UTF8String], &uploadLimits);
        VLMuxPool *fallbackDownload = downloadConfig != nil
            ? VLMuxPoolShared([downloadIdentity UTF8String], &downloadLimits) : NULL;
        if (fallbackUpload != NULL) VLMuxPoolSetClassic(fallbackUpload);
        if (fallbackDownload != NULL) VLMuxPoolSetClassic(fallbackDownload);
        VLMuxPoolRelease(fallbackUpload);
        VLMuxPoolRelease(fallbackDownload);
        return -1;
    }
    if (transport != NULL) {
        int descriptor = VLTransportDescriptor(transport);
        if (descriptor >= 0) link->fd = OGCoreSocketDuplicate(descriptor);
        if (link->fd >= 0 && link->fd < 1024 && [self watchLink:link]) {
            if (vision) [self armVision:link];
            return 1;
        }
    }
    if (_lastFailure.length == 0) {
        [self setFailure:(self->_config.transport == VLTransportGRPC
            ? @"gRPC: транспорт не поднялся" : @"XHTTP: транспорт не поднялся")];
    }
    if (failure) *failure = transport == NULL ? _dialFailure : 1;
    VLLinkClose(link);
    return 0;
}

- (BOOL)secureLink:(VLLink *)link failure:(int *)failure {
    if (self->_config.protocol != 0) return YES;
    const char *encryption = [self->_config.encryption UTF8String] ?: "";
    if (VLEncryptionIsPlain(encryption)) return YES;

    NSString *identity = [NSString stringWithFormat:@"%@|%u|%@",
                          self->_config.host, (unsigned)self->_config.port,
                          self->_config.uuid ?: @""];
    VLEncryptionClient *client = VLEncryptionClientShared([identity UTF8String],
                                                          encryption,
                                                          VLEncryptionHardwareAES());
    link->encryptionClient = client;
    int status = 2;
    if (client != NULL) {
        VLEncryptionIO io;
        memset(&io, 0, sizeof(io));
        io.context = link;
        io.read = VLLinkEncryptionRead;
        io.write = VLLinkEncryptionWrite;
        VLEncryption *encryptionState = VLEncryptionOpen(client, &io, &status);
        link->encryption = encryptionState;
        if (encryptionState != NULL) return YES;
    } else {
        link->encryption = NULL;
    }

    NSString *message = @"VLESS Encryption: некорректный ключ";
    if (status == 1) message = @"VLESS Encryption: сервер не ответил";
    else if (status == 3) message = @"VLESS Encryption: сервер не принял ключ";
    [self setFailure:message];
    if (failure) *failure = status == 1 ? 1 : 3;
    VLLinkClose(link);
    return NO;
}

- (BOOL)openCarrier:(VLLink *)link timeout:(NSTimeInterval)timeout vision:(BOOL)vision failure:(int *)failure {
    if (![self openStream:link timeout:timeout vision:vision alpn:nil failure:failure]) return NO;
    if ([self->_config usesHTTPTransport]) {
        if (![self attachTransportToLink:link download:nil]) {
            [self setFailure:(self->_config.transport == VLTransportGRPC
                ? @"gRPC: транспорт не поднялся" : @"XHTTP: транспорт не поднялся")];
            if (failure) *failure = 3;
            VLLinkClose(link);
            return NO;
        }
    } else if (self->_config.transport == VLTransportWS || self->_config.transport == VLTransportHTTPUpgrade) {
        if (![self upgradeLink:link]) {
            if (self->_lastFailure.length == 0) [self setUpgradeFailure:link];
            if (failure) *failure = 3;
            VLLinkClose(link);
            return NO;
        }
    }
    return YES;
}

- (BOOL)openLink:(VLLink *)link timeout:(NSTimeInterval)timeout vision:(BOOL)vision shared:(BOOL)shared failure:(int *)failure {
    if (shared) {
        int sharedResult = [self openSharedLink:link vision:vision failure:failure];
        if (sharedResult == 0) return NO;
        if (sharedResult > 0) return [self secureLink:link failure:failure];
    }
    if (![self openCarrier:link timeout:timeout vision:vision failure:failure]) return NO;
    return [self secureLink:link failure:failure];
}

- (BOOL)openStream:(VLLink *)link timeout:(NSTimeInterval)timeout vision:(BOOL)vision alpn:(NSArray *)alpn failure:(int *)failure {
    NSArray *offered = [self offeredALPN:alpn];
    memset(link, 0, sizeof(*link));
    link->fd = -1;
    if (vision) [self armVision:link];
    if ([self isCancelled] || ![self->_config isSupported]) {
        if (failure) *failure = [self isCancelled] ? 1 : 4;
        return NO;
    }

    int connectFailure = 0;
    int fd = OGCoreSocketConnect([self->_config.host UTF8String], self->_config.port,
                                 timeout, &connectFailure, NULL);
    if (fd < 0) {
        [self setFailure:[VLESSSession descriptionForConnectFailure:connectFailure]];
        if (failure) *failure = 1;
        return NO;
    }
    struct timeval ioTimeout = {(time_t)timeout,
        (suseconds_t)((timeout - (time_t)timeout) * 1000000.0)};
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &ioTimeout, sizeof(ioTimeout));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &ioTimeout, sizeof(ioTimeout));
    link->fd = fd;
    if (![self watchLink:link]) {
        VLLinkClose(link);
        if (failure) *failure = 1;
        return NO;
    }
    if (self->_config.security == VLSecurityNone) return YES;

    OGCoreTLSConfig tlsConfig;
    memset(&tlsConfig, 0, sizeof(tlsConfig));
    NSString *sni = self->_config.sni.length ? self->_config.sni : self->_config.host;
    const char *sniBytes = [sni UTF8String];
    if (sniBytes == NULL) {
        VLLinkClose(link);
        if (failure) *failure = 4;
        return NO;
    }
    const char *alpnPointers[8];
    uint32_t alpnCount = 0;
    for (NSString *protocol in offered) {
        if (alpnCount >= 8) break;
        const char *bytes = [protocol UTF8String];
        if (bytes == NULL || bytes[0] == 0 || strlen(bytes) > 255) continue;
        alpnPointers[alpnCount++] = bytes;
    }
    tlsConfig.sni = sniBytes;
    tlsConfig.alpn = alpnPointers;
    tlsConfig.alpnCount = alpnCount;
    tlsConfig.profile = OGCoreTLSProfileNamed([self->_config.fingerprint UTF8String] ?: "chrome");
    tlsConfig.allowInsecure = self->_config.allowInsecure ? 1 : 0;
    tlsConfig.trust = VLTLSTrust();
    tlsConfig.timeoutMs = timeout >= 1.0 ? (uint32_t)(timeout * 1000.0) : 1;

    uint8_t publicKey[32];
    uint8_t shortID[8];
    uint8_t xrayVersion[3] = {0, 0, 0};
    memset(publicKey, 0, sizeof(publicKey));
    memset(shortID, 0, sizeof(shortID));
    if (self->_config.security == VLSecurityReality) {
        size_t publicKeyLength = 0;
        NSString *publicKeyText = self->_config.publicKey ?: @"";
        NSString *shortIDText = self->_config.shortID ?: @"";
        if (!VLDecodeBase64Bytes([publicKeyText UTF8String],
                                 [publicKeyText lengthOfBytesUsingEncoding:NSUTF8StringEncoding],
                                 publicKey, sizeof(publicKey), &publicKeyLength) ||
            publicKeyLength != sizeof(publicKey) ||
            !VLDecodeHexBytes([shortIDText UTF8String],
                              [shortIDText lengthOfBytesUsingEncoding:NSUTF8StringEncoding],
                              shortID, sizeof(shortID))) {
            if (failure) *failure = 4;
            VLLinkClose(link);
            return NO;
        }
        NSArray *versions = [self->_config.xrayVersion componentsSeparatedByString:@"."];
        if (versions.count == 3) {
            xrayVersion[0] = (uint8_t)[[versions objectAtIndex:0] integerValue];
            xrayVersion[1] = (uint8_t)[[versions objectAtIndex:1] integerValue];
            xrayVersion[2] = (uint8_t)[[versions objectAtIndex:2] integerValue];
            tlsConfig.xrayVersion = xrayVersion;
        }
        tlsConfig.realityPublicKey = publicKey;
        tlsConfig.realityShortId = shortID;
    }

    OGCoreTLSResult result;
    memset(&result, 0, sizeof(result));
    OGCoreTLS *tls = OGCoreTLSConnect(link->fd, &tlsConfig, &result);
    link->tls = tls;
    if (tls == NULL) {
        if (self->_config.security == VLSecurityReality) {
            if (result.status == OGCoreTLSStatusReality) {
                [self setFailure:@"REALITY: сервер не принял ключ"];
                if (failure) *failure = 3;
            } else if (result.status == OGCoreTLSStatusClosed ||
                       result.status == OGCoreTLSStatusTimeout) {
                [self setFailure:@"REALITY: сервер не ответил"];
                if (failure) *failure = 1;
            } else {
                [self setFailure:@"REALITY: рукопожатие не удалось"];
                if (failure) *failure = 2;
            }
        } else {
            NSString *message;
            if (result.status == OGCoreTLSStatusClosed) {
                message = @"TLS: сервер разорвал соединение";
            } else if (result.status == OGCoreTLSStatusTimeout) {
                message = @"TLS: сервер не ответил";
            } else if (result.status == OGCoreTLSStatusCertificate) {
                int verifyError = result.verifyError;
                if (verifyError == 62 || verifyError == 64) {
                    message = @"TLS: сертификат выдан на другое имя, проверьте SNI";
                } else if (verifyError == 9) {
                    message = @"TLS: сертификат ещё не действует, проверьте дату на устройстве";
                } else if (verifyError == 10) {
                    message = @"TLS: сертификат сервера просрочен";
                } else if (verifyError == 18 || verifyError == 19) {
                    message = @"TLS: самоподписанный сертификат";
                } else if (verifyError == 20 || verifyError == 21) {
                    message = @"TLS: сертификат выдан недоверенным центром";
                } else if (verifyError == 2) {
                    message = @"TLS: сертификат выдан недоверенным центром";
                } else {
                    message = @"TLS: сертификат не прошёл проверку";
                }
            } else if (result.status == OGCoreTLSStatusProtocol ||
                       result.status == OGCoreTLSStatusAlert) {
                message = @"TLS: сервер отклонил рукопожатие";
            } else {
                message = @"TLS: рукопожатие не удалось";
            }
            [self setFailure:message];
            if (failure) *failure = 2;
        }
        VLLinkClose(link);
        return NO;
    }

    if (self->_config.security != VLSecurityReality &&
        [VLESSCertificateTrust appliesToConfig:self->_config]) {
        NSString *hashText = nil;
        if (result.hasCertificateHash) {
            NSMutableString *hex = [NSMutableString stringWithCapacity:64];
            for (int i = 0; i < 32; i++) [hex appendFormat:@"%02x", result.certificateHash[i]];
            hashText = hex;
        }
        if (![[VLESSCertificateTrust shared] acceptCertificate:hashText
                                                       forConfig:self->_config
                                                        verified:result.verified != 0]) {
            DLog(@"[vless] сертификат %@ изменился", self->_config.host);
            [self setFailure:@"Сертификат сервера изменился, возможен перехват трафика. Нажмите на сервер, чтобы решить, доверять ли ему"];
            if (failure) *failure = 2;
            VLLinkClose(link);
            return NO;
        }
    }
    if (self->_config.security == VLSecurityReality) {
        strlcpy(link->selectedALPN, "h2", sizeof(link->selectedALPN));
    } else {
        size_t alpnLength = strlen(result.alpn);
        if (alpnLength < sizeof(link->selectedALPN))
            strlcpy(link->selectedALPN, result.alpn, sizeof(link->selectedALPN));
    }
    OGCoreLog(@"[vless] %@: %s %s", self->_config.host,
              OGCoreTLSVersionName(result.version) ?: "TLS",
              OGCoreTLSCipherName(result.cipher) ?: "");
    link->kind = 1;
    return YES;
}

- (BOOL)upgradeLink:(VLLink *)link {
    NSString *host = self->_config.hostHeader.length ? self->_config.hostHeader
                   : (self->_config.sni.length ? self->_config.sni : self->_config.host);
    if (host.length == 0) return NO;
    if ([host rangeOfString:@":"].location != NSNotFound && ![host hasPrefix:@"["])
        host = [NSString stringWithFormat:@"[%@]", host];
    NSString *path = self->_config.path.length ? self->_config.path : @"/";
    if (![path hasPrefix:@"/"]) path = [@"/" stringByAppendingString:path];
    uint8_t random[16];
    arc4random_buf(random, sizeof(random));
    char key[32];
    EVP_EncodeBlock((unsigned char *)key, random, 16);
    NSString *request = [NSString stringWithFormat:
        @"GET %@ HTTP/1.1\r\nHost: %@\r\nUser-Agent: Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1\r\nConnection: Upgrade\r\nUpgrade: websocket\r\nSec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\n\r\n",
        path, host, key];
    const char *bytes = [request UTF8String];
    if (bytes == NULL) return NO;
    link->upgradeRequest = strdup(bytes);
    if (link->upgradeRequest == NULL) return NO;
    if (!VLLinkWriteSocketRaw(link, (const uint8_t *)bytes, strlen(bytes))) return NO;

    char response[4096];
    size_t length = 0;
    if (!VLLinkReadUntilMarker(link, response, sizeof(response), &length, "\r\n\r\n")) {
        link->httpStatus = -1;
        return NO;
    }
    int status = 0;
    if (sscanf(response, "HTTP/%*s %d", &status) != 1) status = -1;
    link->httpStatus = status;
    if (status != 101) return NO;
    if (self->_config.transport == VLTransportWS) {
        char challenge[128];
        snprintf(challenge, sizeof(challenge), "%s258EAFA5-E914-47DA-95CA-C5AB0DC85B11", key);
        unsigned char digest[20];
        SHA1((const unsigned char *)challenge, strlen(challenge), digest);
        char expected[32];
        EVP_EncodeBlock((unsigned char *)expected, digest, 20);
        char lower[4096];
        for (size_t i = 0; i < length && i + 1 < sizeof(lower); i++) {
            char c = response[i];
            lower[i] = (c >= 'A' && c <= 'Z') ? (char)(c + 32) : c;
        }
        lower[length < sizeof(lower) ? length : sizeof(lower) - 1] = 0;
        char *header = strstr(lower, "sec-websocket-accept:");
        if (header == NULL) return NO;
        header += strlen("sec-websocket-accept:");
        while (*header == ' ' || *header == '\t') header++;
        if (strncasecmp(header, expected, strlen(expected)) != 0) return NO;
        link->websocket = 1;
    }
    strlcpy(link->earlyDataHeader, [self->_config.earlyDataHeader UTF8String] ?: "", sizeof(link->earlyDataHeader));
    int earlyData = self->_config.earlyData;
    if (earlyData < 0) earlyData = 0;
    if (earlyData > 65536) earlyData = 65536;
    link->earlyDataLength = (unsigned)earlyData;
    if (self->_config.transport == VLTransportWS) {
        int heartbeat = self->_config.heartbeatPeriod;
        if (heartbeat > 3600) heartbeat = 3600;
        link->heartbeatPeriod = heartbeat > 0 ? heartbeat : 0;
        link->websocket = 1;
    }
    link->upgradeState = 2;
    return YES;
}

- (BOOL)attachTransportToLink:(VLLink *)link download:(VLESSConfig *)download {
    VLTransportOptions options;
    memset(&options, 0, sizeof(options));
    if (![self->_config fillTransportOptions:&options]) return NO;
    if (self->_config.transport == VLTransportXHTTP)
        options.var2 = VLConfigOpenUsesHTTP11(self->_config, link->selectedALPN);
    OGCoreH2Callbacks baseCallbacks;
    VLLinkFillH2Callbacks(link, &baseCallbacks);
    if (download != nil) {
        if (options.var0 != 2) return NO;
        VLTransportOptions downloadOptions;
        memset(&downloadOptions, 0, sizeof(downloadOptions));
        if (![download fillTransportOptions:&downloadOptions]) return NO;
        if (download.transport == VLTransportXHTTP)
            downloadOptions.var2 = VLConfigOpenUsesHTTP11(download, link->selectedALPN);
        VLStream uploadStream;
        memset(&uploadStream, 0, sizeof(uploadStream));
        char uploadHTTP11 = 0;
        if (![self openUploadStream:&uploadStream http11:&uploadHTTP11]) {
            OGCoreLog(@"[vless] канал отправки не открылся");
            return NO;
        }
        options.var2 = uploadHTTP11;
        OGCoreH2Callbacks uploadCallbacks;
        VLStreamToH2Callbacks(&uploadStream, &uploadCallbacks);
        link->transport = VLTransportCreateSplit(&options, &downloadOptions,
            &baseCallbacks, &uploadCallbacks, VLESSSessionSplitBuilder, self);
        [self watchLink:link];
    } else {
        link->transport = VLTransportCreate(&options, &baseCallbacks,
            VLESSSessionSplitBuilder, self);
    }
    if (link->transport == NULL) {
        OGCoreLog(@"[vless] транспорт %@ не создан", [self->_config transportTag]);
        return NO;
    }
    return YES;
}

- (BOOL)openUploadStream:(VLStream *)stream http11:(char *)http11 {
    VLLink *link = calloc(1, sizeof(VLLink));
    if (link == NULL) return NO;
    int failure = 1;
    if (![self openStream:link timeout:10.0 vision:NO alpn:nil failure:&failure]) {
        free(link);
        return NO;
    }
    if (http11 != NULL)
        *http11 = VLConfigOpenUsesHTTP11(self->_config, link->selectedALPN);
    VLStreamSetLink(stream, link);
    return YES;
}

- (BOOL)openSecondaryStream:(VLStream *)stream {
    VLLink *link = calloc(1, sizeof(VLLink));
    if (link == NULL) return NO;
    int failure = 1;
    NSArray *alpn = [NSArray arrayWithObject:@"http/1.1"];
    if (![self openStream:link timeout:10.0 vision:NO alpn:alpn failure:&failure]) {
        free(link);
        return NO;
    }
    VLStreamSetLink(stream, link);
    return YES;
}

- (int)dialSharedStream:(VLStream *)stream download:(BOOL)download {
    VLESSConfig *config = download ? [self->_config downloadConfig] : self->_config;
    if (config == nil) {
        self->_dialFailure = 1;
        return 0;
    }
    VLESSSession *session = [[VLESSSession alloc] initWithConfig:config];
    int failure = 1;
    int result = 0;
    VLLink *link = calloc(1, sizeof(VLLink));
    if (link != NULL) {
        if (![self isCancelled]) {
            if ([session openStream:link timeout:10.0 vision:NO alpn:nil failure:&failure]) {
                if (config.security != VLSecurityTLS ||
                    strcmp(link->selectedALPN, "h2") == 0) {
                    VLStreamSetLink(stream, link);
                    link = NULL;
                    result = 1;
                } else {
                    VLLinkClose(link);
                    result = -1;
                }
            }
        }
        if (link != NULL) {
            VLLinkClose(link);
            free(link);
        }
    }
    self->_dialFailure = failure;
    if (session.lastFailure.length != 0) {
        NSString *message = session.lastFailure;
        if (download)
            message = [NSString stringWithFormat:@"Канал скачивания: %@", message];
        [self setFailure:message];
    }
    [session release];
    return result;
}

- (BOOL)sendProxyHeaderOn:(VLLink *)link host:(NSString *)host port:(uint16_t)port command:(int)command payload:(const uint8_t *)payload length:(size_t)length {
    const char *hostBytes = [host UTF8String];
    if (hostBytes == NULL || host.length == 0) return NO;
    link->sharedFlag = 1;

    if (self->_config.protocol == 4 || self->_config.protocol == 5) {
        OGProxyIO io;
        memset(&io, 0, sizeof(io));
        io.context = link;
        io.read = VLProxyRead;
        io.write = VLProxyWrite;
        io.ready = VLProxyReady;
        io.descriptor = VLProxyDescriptor;
        const char *username = [self->_config.username UTF8String] ?: "";
        const char *password = [self->_config.password UTF8String] ?: "";
        int connected;
        if (self->_config.protocol == 4) {
            connected = OGProxySOCKSConnect(&io, username, password, 0, hostBytes,
                                            port, NULL, 0, NULL);
        } else {
            connected = OGProxyHTTPConnect(&io, username, password, hostBytes, port);
        }
        if (connected == 0) {
            OGCoreLog(@"[vless] %@ прокси не открыл соединение", self->_config.name);
            [self setFailure:[NSString stringWithFormat:@"%@: прокси не открыл соединение",
                               [self protocolName]]];
            return NO;
        }
        if (length != 0) {
            if (!VLLinkWriteRaw(link, payload, length)) return NO;
        }
        return YES;
    }

    VLICodecOptions codecOptions;
    memset(&codecOptions, 0, sizeof(codecOptions));
    if (![self->_config fillCodecOptions:&codecOptions]) return NO;
    OGProxyCodec *codec = OGProxyCodecCreate((const OGProxyOptions *)&codecOptions,
                                             command == 2, hostBytes, port);
    link->codec = codec;
    if (codec == NULL) return NO;
    static const uint8_t empty = 0;
    const uint8_t *data = payload != NULL ? payload : &empty;
    return VLLinkWriteRaw(link, data, length);
}

- (void)relayClient:(int)clientFd overLink:(VLLink *)link forwarded:(char *)forwarded delivered:(char *)delivered {
    if (clientFd < 0 || link == NULL) return;
    NSMutableData *responseHeader = [NSMutableData data];
    BOOL headerSkipped = NO;
    uint8_t buffer[16384];
    for (;;) {
        fd_set readSet;
        FD_ZERO(&readSet);
        FD_SET(clientFd, &readSet);
        FD_SET(link->fd, &readSet);
        int maxFd = clientFd > link->fd ? clientFd : link->fd;
        BOOL pending = (link->ssl && SSL_pending(link->ssl) > 0) ||
                       (link->kind == 2 && vlRealityPending(&link->real) > 0) ||
                       (link->tls && OGCoreTLSPending((OGCoreTLS *)link->tls) > 0) ||
                       (link->transport && VLTransportPending((VLTransport *)link->transport) > 0) ||
                       (link->encryption && VLEncryptionPending((VLEncryption *)link->encryption) > 0) ||
                       (link->websocket && link->wsBufferOffset < link->wsBufferLength);
        int transportTimer = -1;
        if (link->transport != NULL) {
            transportTimer = VLTransportTimerMillis((VLTransport *)link->transport);
            if (transportTimer == 0) {
                if (VLTransportTick((VLTransport *)link->transport) == 0) break;
                transportTimer = VLTransportTimerMillis((VLTransport *)link->transport);
            }
        }
        struct timeval wait;
        struct timeval *waitPointer = NULL;
        if (transportTimer >= 0) {
            wait.tv_sec = transportTimer / 1000;
            wait.tv_usec = (transportTimer % 1000) * 1000;
            waitPointer = &wait;
        }
        int ready = pending ? 1 : select(maxFd + 1, &readSet, NULL, NULL, waitPointer);
        if (ready < 0) { if (errno == EINTR) continue; break; }
        if (pending) { FD_ZERO(&readSet); FD_SET(link->fd, &readSet); }
        if (FD_ISSET(clientFd, &readSet)) {
            ssize_t n = recv(clientFd, buffer, sizeof(buffer), 0);
            if (n <= 0) break;
            if (!VLLinkWrite(link, buffer, (size_t)n)) break;
            if (forwarded) *forwarded = 1;
        }
        if (FD_ISSET(link->fd, &readSet)) {
            ssize_t n = VLLinkRead(link, buffer, sizeof(buffer));
            if (n == VL_AGAIN) continue;
            if (n <= 0) break;
            const uint8_t *out = buffer;
            size_t outLength = (size_t)n;
            if (!headerSkipped && self->_config.protocol == 0) {
                [responseHeader appendBytes:buffer length:outLength];
                size_t headerLength = 0;
                VLESSStatus parsed = VLParseResponse(responseHeader.bytes, responseHeader.length, &headerLength);
                if (parsed == VLESSNeedMoreData) continue;
                if (parsed != VLESSOk) break;
                headerSkipped = YES;
                out = (const uint8_t *)responseHeader.mutableBytes + headerLength;
                outLength = responseHeader.length - headerLength;
                ssize_t kept = VLLinkAfterVLESSHeader(link, (uint8_t *)out, outLength);
                if (kept < 0) break;
                outLength = (size_t)kept;
                if (!outLength) continue;
            } else {
                headerSkipped = YES;
            }
            size_t sent = 0;
            while (sent < outLength) {
                ssize_t w = OGCoreSocketSend(clientFd, out + sent, outLength - sent);
                if (w > 0) { sent += (size_t)w; continue; }
                if (w < 0 && errno == EINTR) continue;
                break;
            }
            if (sent < outLength) break;
            if (delivered) *delivered = 1;
        }
    }
}

- (int)runProbeThroughHost:(NSString *)host port:(uint16_t)port timeout:(NSTimeInterval)timeout latencyMillis:(int *)latencyMillis {
    if (self->_config.protocol == 7) return [self probeHysteriaThroughHost:host port:port timeout:timeout latencyMillis:latencyMillis];
    struct timeval start, now;
    gettimeofday(&start, NULL);
    VLLink link;
    int failure = 0;
    if (![self openLink:&link timeout:timeout vision:[self->_config usesVision]
                  shared:NO failure:&failure]) return failure;
    NSString *requestString = [NSString stringWithFormat:
        @"GET /generate_204 HTTP/1.1\r\nHost: %@\r\nUser-Agent: Mozilla/5.0\r\nConnection: close\r\n\r\n", host];
    const char *requestBytes = [requestString UTF8String];
    if (![self sendProxyHeaderOn:&link host:host port:port command:1 payload:(const uint8_t *)requestBytes length:strlen(requestBytes)]) {
        VLLinkClose(&link);
        return VLProbeRejected;
    }
    struct timeval tv = {(time_t)timeout, 0};
    setsockopt(link.fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    uint8_t buffer[4096];
    size_t have = 0, headerLength = 0;
    BOOL headerParsed = self->_config.protocol != 0;
    NSTimeInterval deadline = [NSDate timeIntervalSinceReferenceDate] + timeout;
    while ([NSDate timeIntervalSinceReferenceDate] < deadline) {
        if (have >= sizeof(buffer)) break;
        if (link.transport != NULL) {
            int timer = VLTransportTimerMillis((VLTransport *)link.transport);
            if (timer == 0 && VLTransportTick((VLTransport *)link.transport) == 0) break;
        }
        ssize_t n = VLLinkRead(&link, buffer + have, sizeof(buffer) - have);
        if (n == VL_AGAIN) {
            if (link.transport != NULL) VLTransportTick((VLTransport *)link.transport);
            usleep(10000);
            continue;
        }
        if (n <= 0) break;
        have += (size_t)n;
        if (!headerParsed) {
            VLESSStatus parsed = VLParseResponse(buffer, have, &headerLength);
            if (parsed == VLESSNeedMoreData) continue;
            if (parsed != VLESSOk) { VLLinkClose(&link); return VLProbeRejected; }
            headerParsed = YES;
            memmove(buffer, buffer + headerLength, have - headerLength);
            have -= headerLength;
            ssize_t kept = VLLinkAfterVLESSHeader(&link, buffer, have);
            if (kept < 0) { VLLinkClose(&link); return VLProbeRejected; }
            have = (size_t)kept;
            headerLength = 0;
        }
        if (have >= 12) break;
    }
    VLLinkClose(&link);
    if (!headerParsed || have < 12 || memcmp(buffer, "HTTP/1.", 7) != 0) return VLProbeRejected;
    if (memcmp(buffer + 9, "204", 3) != 0 && memcmp(buffer + 9, "200", 3) != 0) return VLProbeRejected;
    gettimeofday(&now, NULL);
    if (latencyMillis) *latencyMillis = (int)((now.tv_sec - start.tv_sec) * 1000 + (now.tv_usec - start.tv_usec) / 1000);
    return VLProbeOK;
}

- (OGHysteriaClient *)hysteriaClient {
    NSString *remembered = [[VLESSCertificateTrust shared] rememberedCertificateForConfig:self->_config] ?: @"";
    NSString *hopPorts = self->_config.hopPorts ?: @"";
    NSString *pinned = self->_config.pinnedCertificate ?: @"";
    NSString *key = [NSString stringWithFormat:@"%@|%u|%@|%@|%@|%@|%d|%@|%ld|%@",
                     self->_config.host ?: @"", (unsigned)self->_config.port,
                     self->_config.password ?: @"", self->_config.sni ?: @"",
                     self->_config.obfsPassword ?: @"", pinned,
                     self->_config.allowInsecure ? 1 : 0, hopPorts,
                     (long)self->_config.hopInterval, remembered];
    @synchronized([VLESSSession class]) {
        if (gVLLESSSessionHysteriaClients == nil)
            gVLLESSSessionHysteriaClients = [[NSMutableDictionary alloc] init];
        NSValue *value = [gVLLESSSessionHysteriaClients objectForKey:key];
        OGHysteriaClient *cached = value != NULL ? [value pointerValue] : NULL;
        if (cached != NULL) {
            if (OGHysteriaClientAlive(cached) != 0) {
                OGHysteriaClientRetain(cached);
                return cached;
            }
            [gVLLESSSessionHysteriaClients removeObjectForKey:key];
            OGHysteriaClientRelease(cached);
        }
    }
    if ([self isCancelled]) return NULL;

    const char *host = [self->_config.host UTF8String];
    const char *sni = [self->_config.sni UTF8String];
    const char *password = [self->_config.password UTF8String];
    const char *method = [self->_config.method UTF8String];
    const char *obfs = "";
    if (method != NULL && strcmp(method, "salamander") == 0)
        obfs = [self->_config.obfsPassword UTF8String] ?: "";
    if (host == NULL || strlen(host) > 255 || sni == NULL || strlen(sni) > 255 ||
        password == NULL || strlen(password) >= 512 ||
        obfs == NULL || strlen(obfs) >= 256) {
        [self setFailure:@"Неверные параметры сервера"];
        return NULL;
    }

    OGHysteriaClientConfig config;
    memset(&config, 0, sizeof(config));
    strlcpy(config.host, host, sizeof(config.host));
    strlcpy(config.sni, sni, sizeof(config.sni));
    strlcpy(config.password, password, sizeof(config.password));
    strlcpy(config.obfsPassword, obfs, sizeof(config.obfsPassword));
    config.port = self->_config.port;
    NSArray *ranges = [self->_config hopPortRanges];
    for (NSArray *range in ranges) {
        if (config.hopCount >= 16) break;
        if (range.count < 2) continue;
        config.hopPorts[config.hopCount][0] = (uint16_t)[[range objectAtIndex:0] integerValue];
        config.hopPorts[config.hopCount][1] = (uint16_t)[[range objectAtIndex:1] integerValue];
        config.hopCount++;
    }
    int hopInterval = self->_config.hopInterval;
    if (hopInterval >= 1) {
        int milliseconds = 1000 * hopInterval;
        if (hopInterval >= 3600) milliseconds = 3600000;
        config.hopInterval = milliseconds;
    }
    config.allowInsecure = self->_config.allowInsecure ? 1 : 0;
    if (self->_config.pinnedCertificate.length == 64 &&
        VLDecodeHexBytes([self->_config.pinnedCertificate UTF8String], 64,
                         config.pinned, sizeof(config.pinned))) {
        config.pinnedValid = 1;
    }
    if (remembered.length == 64 &&
        VLDecodeHexBytes([remembered UTF8String], 64,
                         config.remembered, sizeof(config.remembered))) {
        config.rememberedValid = 1;
    }
    config.caPem = VLHysteriaTrustPEM();

    int certificateInfo[10];
    memset(certificateInfo, 0, sizeof(certificateInfo));
    char errorText[256];
    memset(errorText, 0, sizeof(errorText));
    OGHysteriaClient *client = OGHysteriaClientCreate(&config, certificateInfo,
                                                      errorText, sizeof(errorText));
    BOOL applies = [VLESSCertificateTrust appliesToConfig:self->_config];
    if (applies && certificateInfo[0] != 0) {
        NSString *hash = VLHysteriaCertificateText(certificateInfo);
        if (client != NULL) {
            [[VLESSCertificateTrust shared] acceptCertificate:hash
                                                       forConfig:self->_config
                                                        verified:YES];
        }
    }
    if (client == NULL) {
        if (applies && certificateInfo[1] != 0) {
            NSString *hash = VLHysteriaCertificateText(certificateInfo);
            [[VLESSCertificateTrust shared] recordChangedCertificate:hash
                                                              forConfig:self->_config];
            OGCoreLog(@"[vless] сертификат %@ изменился", self->_config.name);
            [self setFailure:@"Сертификат сервера изменился, возможен перехват трафика. Нажмите на сервер, чтобы решить, доверять ли ему"];
            return NULL;
        }
        NSString *message = VLHysteriaErrorMessage(errorText);
        OGCoreLog(@"[vless] hysteria %@: %@", self->_config.name, message);
        [self setFailure:message];
        return NULL;
    }

    @synchronized([VLESSSession class]) {
        if (gVLLESSSessionHysteriaClients == nil)
            gVLLESSSessionHysteriaClients = [[NSMutableDictionary alloc] init];
        NSValue *value = [gVLLESSSessionHysteriaClients objectForKey:key];
        OGHysteriaClient *existing = value != NULL ? [value pointerValue] : NULL;
        if (existing != NULL && OGHysteriaClientAlive(existing) != 0) {
            OGHysteriaClientClose(client);
            OGHysteriaClientRelease(client);
            OGHysteriaClientRetain(existing);
            client = existing;
        } else {
            if (existing != NULL) OGHysteriaClientRelease(existing);
            [gVLLESSSessionHysteriaClients setObject:[NSValue valueWithPointer:client]
                                               forKey:key];
            OGHysteriaClientRetain(client);
        }
    }
    return client;
}

- (int)probeHysteriaThroughHost:(NSString *)host port:(uint16_t)port timeout:(NSTimeInterval)timeout latencyMillis:(int *)latencyMillis {
    struct timeval start, now;
    gettimeofday(&start, NULL);
    OGHysteriaClient *client = [self hysteriaClient];
    if (client == NULL) return 1;
    int descriptors[2] = {-1, -1};
    if (socketpair(AF_UNIX, SOCK_STREAM, 0, descriptors) != 0) {
        OGHysteriaClientRelease(client);
        return 3;
    }
    OGCoreSocketPrepare(descriptors[1]);
    NSString *request = [NSString stringWithFormat:
        @"GET /generate_204 HTTP/1.1\r\nHost: %@\r\nUser-Agent: Mozilla/5.0\r\nConnection: close\r\n\r\n", host];
    const char *requestBytes = [request UTF8String];
    void *stream = OGHysteriaTCPStart(client, descriptors[0], [host UTF8String], port,
                                      requestBytes, strlen(requestBytes));
    if (stream == NULL) {
        close(descriptors[0]);
        close(descriptors[1]);
        OGHysteriaClientRelease(client);
        [self setFailure:@"Сервер не открыл соединение"];
        return 3;
    }
    struct timeval receiveTimeout = {(time_t)timeout,
        (suseconds_t)((timeout - (time_t)timeout) * 1000000.0)};
    setsockopt(descriptors[1], SOL_SOCKET, SO_RCVTIMEO, &receiveTimeout,
               sizeof(receiveTimeout));
    uint8_t response[64];
    size_t have = 0;
    BOOL received = NO;
    while (have < 12 && have < sizeof(response)) {
        ssize_t n = recv(descriptors[1], response + have, sizeof(response) - have, 0);
        if (n <= 0) break;
        received = YES;
        have += (size_t)n;
    }
    close(descriptors[1]);
    OGHysteriaTCPWait(stream);
    OGHysteriaClientRelease(client);
    if (!received || have < 12 || memcmp(response, "HTTP/1.", 7) != 0) {
        [self setFailure:@"Нет ответа через сервер"];
        return 3;
    }
    if (memcmp(response + 9, "204", 3) != 0 && memcmp(response + 9, "200", 3) != 0) {
        [self setFailure:[NSString stringWithFormat:@"Сайт ответил «%.*s»",
                          (int)(have < 15 ? have : 15), response]];
        return 3;
    }
    gettimeofday(&now, NULL);
    if (latencyMillis != NULL)
        *latencyMillis = (int)((now.tv_sec - start.tv_sec) * 1000 +
                               (now.tv_usec - start.tv_usec) / 1000);
    return 0;
}

- (BOOL)relayHysteriaClient:(int)clientFd host:(NSString *)host port:(uint16_t)port okReply:(NSData *)okReply initialData:(NSData *)initialData {
    OGHysteriaClient *client = [self hysteriaClient];
    if (client == NULL) return NO;
    if (okReply.length != 0) {
        const uint8_t *bytes = okReply.bytes;
        size_t sent = 0;
        while (sent < okReply.length) {
            ssize_t n = OGCoreSocketSend(clientFd, bytes + sent, okReply.length - sent);
            if (n > 0) { sent += (size_t)n; continue; }
            if (n < 0 && errno == EINTR) continue;
            break;
        }
        if (sent < okReply.length) {
            OGHysteriaClientRelease(client);
            close(clientFd);
            return YES;
        }
    }
    const void *bytes = initialData.bytes;
    size_t length = initialData.length;
    uint8_t initial[4096];
    if (length == 0) {
        struct timeval receiveTimeout = {5, 0};
        setsockopt(clientFd, SOL_SOCKET, SO_RCVTIMEO, &receiveTimeout,
                   sizeof(receiveTimeout));
        ssize_t n = recv(clientFd, initial, sizeof(initial), 0);
        receiveTimeout.tv_sec = 0;
        receiveTimeout.tv_usec = 0;
        setsockopt(clientFd, SOL_SOCKET, SO_RCVTIMEO, &receiveTimeout,
                   sizeof(receiveTimeout));
        if (n > 0) {
            bytes = initial;
            length = (size_t)n;
        } else {
            bytes = NULL;
            length = 0;
        }
    }
    void *stream = OGHysteriaTCPStart(client, clientFd, [host UTF8String], port,
                                      bytes, length);
    if (stream != NULL) OGHysteriaTCPWait(stream);
    else close(clientFd);
    OGHysteriaClientRelease(client);
    return YES;
}

- (void)relayHysteriaAssociation:(int)controlFd {
    OGHysteriaClient *client = [self hysteriaClient];
    if (client == NULL) {
        close(controlFd);
        return;
    }
    void *association = OGHysteriaUDPOpen(client);
    if (association == NULL) {
        OGHysteriaClientRelease(client);
        close(controlFd);
        return;
    }
    uint16_t port = 0;
    int socksFd = OGCoreOpenSOCKSDatagramSocket(&port);
    int hysteriaFd = OGHysteriaUDPDescriptor(association);
    uint8_t *buffer = NULL;
    if (socksFd >= 0 && socksFd < 1024 && hysteriaFd >= 0 && hysteriaFd < 1024)
        buffer = malloc(0x10200);
    BOOL replied = NO;
    if (buffer != NULL && OGCoreSendSOCKSReply(controlFd, 0, port) != 0)
        replied = YES;

    if (replied) {
        struct sockaddr_in peer;
        memset(&peer, 0, sizeof(peer));
        BOOL havePeer = NO;
        for (;;) {
            if ([self isCancelled]) break;
            fd_set readSet;
            FD_ZERO(&readSet);
            FD_SET(controlFd, &readSet);
            FD_SET(socksFd, &readSet);
            FD_SET(hysteriaFd, &readSet);
            int maxFd = controlFd > socksFd ? controlFd : socksFd;
            if (hysteriaFd > maxFd) maxFd = hysteriaFd;
            struct timeval wait = {1, 0};
            int ready = select(maxFd + 1, &readSet, NULL, NULL, &wait);
            if (ready < 0) { if (errno == EINTR) continue; break; }
            if (ready == 0) continue;
            if (FD_ISSET(controlFd, &readSet)) {
                ssize_t n = recv(controlFd, buffer, 512, 0);
                if (n == 0 || (n < 0 && errno != EINTR && errno != EAGAIN &&
                               errno != EWOULDBLOCK)) break;
            }
            if (FD_ISSET(socksFd, &readSet)) {
                for (int count = 0; count < 64; count++) {
                    struct sockaddr_in sender;
                    socklen_t senderLength = sizeof(sender);
                    ssize_t n = recvfrom(socksFd, buffer, 0x10200, 0,
                                         (struct sockaddr *)&sender, &senderLength);
                    if (n < 0) break;
                    if (senderLength < sizeof(sender) || sender.sin_family != AF_INET ||
                        sender.sin_addr.s_addr != htonl(INADDR_LOOPBACK))
                        continue;
                    if (!havePeer) {
                        memcpy(&peer, &sender, sizeof(peer));
                        havePeer = YES;
                    } else if (sender.sin_port != peer.sin_port ||
                               sender.sin_addr.s_addr != peer.sin_addr.s_addr) {
                        continue;
                    }
                    OGCoreSOCKSRequest request;
                    memset(&request, 0, sizeof(request));
                    int offset = OGCoreParseSOCKSDatagram(buffer, (size_t)n, &request);
                    if (offset > 0)
                        OGHysteriaUDPSend(association, request.host, request.port,
                                          buffer + offset, (size_t)n - offset);
                }
            }
            if (FD_ISSET(hysteriaFd, &readSet)) {
                ssize_t n = recv(hysteriaFd, buffer, 0x10200, 0);
                if (n > 0) {
                    if (havePeer)
                        sendto(socksFd, buffer, (size_t)n, 0,
                               (struct sockaddr *)&peer, sizeof(peer));
                } else if (n <= 0 && OGHysteriaClientAlive(client) == 0) {
                    break;
                }
            }
        }
    }
    free(buffer);
    if (socksFd >= 0) close(socksFd);
    OGHysteriaUDPClose(association);
    OGHysteriaClientRelease(client);
    close(controlFd);
}

- (BOOL)openDatagramSocketForFlow:(VLFlow *)flow {
    NSString *configHost = self->_config.host;
    const char *hostBytes = [configHost UTF8String];
    if (hostBytes == NULL || strlen(hostBytes) > 255) return NO;
    char targetHost[256];
    strlcpy(targetHost, hostBytes, sizeof(targetHost));
    uint16_t targetPort = self->_config.port;
    memset(&flow->link, 0, sizeof(flow->link));
    flow->link.fd = -1;
    flow->var1 = -1;
    flow->var2 = NULL;

    if (self->_config.protocol == 3) {
        VLICodecOptions codecOptions;
        memset(&codecOptions, 0, sizeof(codecOptions));
        if (![self->_config fillCodecOptions:&codecOptions]) {
            flow->var2 = NULL;
            return NO;
        }
        flow->var2 = OGShadowsocksPacketSessionCreate(&codecOptions);
        if (flow->var2 == NULL) return NO;
    } else if (self->_config.protocol == 4) {
        int failure = 1;
        if (![self openLink:&flow->link timeout:10.0 vision:NO shared:NO failure:&failure])
            return NO;
        OGProxyIO io;
        memset(&io, 0, sizeof(io));
        io.context = &flow->link;
        io.read = VLProxyRead;
        io.write = VLProxyWrite;
        io.ready = VLProxyReady;
        io.descriptor = VLProxyDescriptor;
        char boundHost[64];
        memset(boundHost, 0, sizeof(boundHost));
        uint16_t boundPort = 0;
        const char *username = [self->_config.username UTF8String] ?: "";
        const char *password = [self->_config.password UTF8String] ?: "";
        if (!OGProxySOCKSConnect(&io, username, password, 1, "0.0.0.0", 0,
                                 boundHost, sizeof(boundHost), &boundPort) ||
            boundPort == 0) {
            VLLinkClose(&flow->link);
            return NO;
        }
        if (strcmp(boundHost, "0.0.0.0") != 0 && strcmp(boundHost, "::") != 0) {
            strlcpy(targetHost, boundHost, sizeof(targetHost));
            targetPort = boundPort;
        }
        flow->link.sharedFlag = 1;
    }

    int fd = VLConnectUDP([NSString stringWithUTF8String:targetHost], targetPort);
    if (fd < 0) {
        VLLinkClose(&flow->link);
        if (flow->var2 != NULL) {
            OGShadowsocksPacketSessionDestroy((OGShadowsocksPacketSession *)flow->var2);
            flow->var2 = NULL;
        }
        return NO;
    }
    flow->var1 = fd;
    return YES;
}

- (VLFlow *)datagramFlowFor:(const VLIdentity *)identity flows:(VLFlow *)flows retryAt:(double *)retryAt {
    if (identity == NULL || flows == NULL) return NULL;
    BOOL cone = NO;
    if (![self usesDatagramSocket])
        cone = [self->_config carriesConeDatagramsToPort:identity->var1] != 0;
    int mode = cone ? 1 : 0;
    VLFlow *firstFree = NULL;
    for (int index = 0; index < 8; index++) {
        VLFlow *flow = &flows[index];
        if (flow->var5 != 0) {
            if (cone) {
                if (flow->var6 == mode) return flow;
            } else if (flow->var6 == mode &&
                       flow->var4 == identity->var1 &&
                       strcmp(flow->var3, identity->var0) == 0) {
                return flow;
            }
        } else if (firstFree == NULL) {
            firstFree = flow;
        }
    }
    if (firstFree == NULL) return NULL;
    double now = [NSDate timeIntervalSinceReferenceDate];
    double retry = retryAt != NULL ? *retryAt : 0;
    if (now < retry) return NULL;
    if (firstFree->var9 == NULL) {
        firstFree->var9 = malloc(0x10200);
        if (firstFree->var9 == NULL) return NULL;
    }
    firstFree->var1 = -1;
    int failure = 1;
    BOOL opened;
    if ([self usesDatagramSocket]) {
        opened = [self openDatagramSocketForFlow:firstFree];
    } else {
        firstFree->link.fd = -1;
        opened = [self openLink:&firstFree->link timeout:10.0 vision:NO shared:YES failure:&failure];
    }
    if (opened) {
        memcpy(firstFree->var3, identity->var0, sizeof(firstFree->var3));
        firstFree->var4 = identity->var1;
        firstFree->var5 = 1;
        firstFree->var6 = (char)mode;
        firstFree->var7 = 0;
        firstFree->var8 = 0;
        firstFree->var10 = 0;
        return firstFree;
    }
    OGCoreLog(@"[vless] UDP-поток %@ не открылся", self->_config.name);
    if (retryAt != NULL) *retryAt = now + 2.0;
    return NULL;
}

- (BOOL)sendConeDatagram:(const uint8_t *)bytes length:(size_t)length to:(const VLIdentity *)to identity:(const char *)identity flow:(VLFlow *)flow {
    if (bytes == NULL || to == NULL || flow == NULL) return NO;
    VLDestination destination;
    memset(&destination, 0, sizeof(destination));
    if (VLDestinationFromHost(to->var0, to->var1, &destination) != 0) return NO;
    if (length == 0 || length > 0x1D66) return NO;
    const int *session = (const int *)identity;
    if (flow->var7 != 0) session = NULL;
    uint8_t frame[7804];
    size_t frameLength = VLXUDPWriteFrame((VLXUDPAddress *)&destination, session,
                                          bytes, length, frame, 7802);
    if (frameLength == 0) return NO;
    if (flow->var7 != 0)
        return VLLinkWrite(&flow->link, frame, frameLength);
    BOOL result = [self sendHeaderOn:&flow->link host:[NSString stringWithUTF8String:VLXUDPHost]
                               port:VLXUDPPort command:VLCmdXUDP payload:frame
                             length:frameLength];
    flow->var7 = result ? 1 : 0;
    return result;
}

- (BOOL)sendDatagram:(const uint8_t *)bytes length:(size_t)length to:(const VLIdentity *)to identity:(const char *)identity flow:(VLFlow *)flow {
    if (flow == NULL) return NO;
    if (flow->var6 != 0)
        return [self sendConeDatagram:bytes length:length to:to identity:identity flow:flow];
    if (flow->var1 >= 0) {
        OGProxyBuffer buffer;
        memset(&buffer, 0, sizeof(buffer));
        int encoded = 0;
        if (flow->var2 != NULL) {
            encoded = OGShadowsocksPacketSeal((OGShadowsocksPacketSession *)flow->var2,
                                              flow->var3, flow->var4, bytes, length,
                                              &buffer);
        } else {
            uint8_t header[300];
            memset(header, 0, sizeof(header));
            int addressLength = OGProxyWriteAddress(header + 3, sizeof(header) - 3,
                                                     flow->var3, flow->var4, 0, 1, 3, 4);
            if (addressLength != 0) {
                encoded = OGProxyBufferAppend(&buffer, header, (size_t)addressLength + 3) &&
                          OGProxyBufferAppend(&buffer, bytes, length);
            }
        }
        BOOL sent = NO;
        if (encoded != 0 && buffer.length != 0) {
            ssize_t n = send(flow->var1, buffer.bytes, buffer.length, 0);
            if (n >= 0) sent = YES;
            else if (errno == EAGAIN || errno == EWOULDBLOCK ||
                     errno == ENOBUFS || errno == ECONNREFUSED) sent = YES;
        }
        OGProxyBufferFree(&buffer);
        return sent;
    }

    uint8_t *framed = malloc(length + 2);
    if (framed == NULL) return NO;
    framed[0] = (uint8_t)(length >> 8);
    framed[1] = (uint8_t)length;
    if (length != 0) memcpy(framed + 2, bytes, length);
    BOOL result = NO;
    if (flow->var7 != 0) {
        result = VLLinkWrite(&flow->link, framed, length + 2);
    } else {
        NSString *target = [NSString stringWithUTF8String:flow->var3];
        if (target != nil) {
            result = [self sendHeaderOn:&flow->link host:target port:flow->var4
                                command:2 payload:framed length:length + 2];
            flow->var7 = result ? 1 : 0;
        }
    }
    free(framed);
    return result;
}

- (BOOL)receiveSocketDatagramsForFlow:(VLFlow *)flow socket:(int)socket client:(const struct sockaddr_in *)client scratch:(uint8_t *)scratch {
    if (flow == NULL || client == NULL || scratch == NULL || flow->var1 < 0) return NO;
    int headerLength = OGCoreWriteSOCKSDatagramHeader(scratch, 262, flow->var3, flow->var4);
    if (headerLength == 0) return NO;
    for (int count = 0; count < 64; count++) {
        ssize_t received = recv(flow->var1, flow->var9, 0x10200, 0);
        if (received < 0) {
            if (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR)
                return YES;
            return errno == ECONNREFUSED;
        }
        if (flow->var2 != NULL) {
            OGProxyBuffer output;
            memset(&output, 0, sizeof(output));
            if (OGShadowsocksPacketOpen((OGShadowsocksPacketSession *)flow->var2,
                                        flow->var9, (unsigned int)received, &output) != 0 &&
                output.bytes != NULL &&
                output.length + (unsigned)headerLength <= 0x10200) {
                memcpy(scratch + headerLength, output.bytes, output.length);
                sendto(socket, scratch, (size_t)output.length + (size_t)headerLength, 0,
                       (const struct sockaddr *)client, sizeof(*client));
            }
            OGProxyBufferFree(&output);
        } else {
            OGCoreSOCKSRequest request;
            memset(&request, 0, sizeof(request));
            int offset = OGCoreParseSOCKSDatagram(flow->var9, (size_t)received, &request);
            if (offset > 0) {
                size_t payloadLength = (size_t)received - (size_t)offset;
                if (payloadLength + (size_t)headerLength <= 0x10200) {
                    memcpy(scratch + headerLength, flow->var9 + offset, payloadLength);
                    sendto(socket, scratch, payloadLength + (size_t)headerLength, 0,
                           (const struct sockaddr *)client, sizeof(*client));
                }
            }
        }
    }
    return YES;
}

- (BOOL)receiveDatagramsForFlow:(VLFlow *)flow socket:(int)socket client:(const struct sockaddr_in *)client scratch:(uint8_t *)scratch {
    if (flow == NULL || client == NULL || scratch == NULL) return NO;
    if (flow->var1 >= 0)
        return [self receiveSocketDatagramsForFlow:flow socket:socket client:client scratch:scratch];
    ssize_t received = VLLinkRead(&flow->link, (uint8_t *)flow->var9 + flow->var10,
                                  0x10200 - flow->var10);
    if (received == VL_AGAIN) return YES;
    if (received < 1) return NO;
    flow->var10 += (unsigned int)received;
    size_t offset = 0;
    if (flow->var8 == 0 && flow->link.sharedFlag == 0) {
        size_t headerLength = 0;
        VLESSStatus parsed = VLParseResponse((const uint8_t *)flow->var9,
                                             flow->var10, &headerLength);
        if (parsed == VLESSNeedMoreData) return YES;
        if (parsed != VLESSOk) return NO;
        flow->var8 = 1;
        offset = headerLength;
        if (flow->link.vision.active) {
            size_t bodyLength = flow->var10 - offset;
            if (flow->link.vision.headerDone == 0) {
                flow->link.vision.headerDone = 1;
                ssize_t kept = 0;
                if (bodyLength != 0)
                    kept = VLVisionUnpad(&flow->link.vision,
                                          (uint8_t *)flow->var9 + offset, bodyLength);
                if (kept < 0) return NO;
                flow->var10 = (unsigned int)(offset + (size_t)kept);
                if (flow->link.vision.directIn) {
                    if (flow->link.encryption != NULL)
                        VLEncryptionPassThrough((VLEncryption *)flow->link.encryption);
                    else if (flow->link.tls != NULL)
                        OGCoreTLSDetach((OGCoreTLS *)flow->link.tls);
                }
            }
        }
    }
    if (flow->var6 != 0)
        return [self deliverConeDatagramsForFlow:flow from:offset socket:socket
                                          client:client scratch:scratch];

    int headerLength = OGCoreWriteSOCKSDatagramHeader(scratch, 262, flow->var3, flow->var4);
    if (headerLength == 0) return NO;
    size_t position = offset;
    while (flow->var10 - position >= 2) {
        size_t payloadLength = ((size_t)flow->var9[position] << 8) |
                               (size_t)flow->var9[position + 1];
        if (flow->var10 - position - 2 < payloadLength) break;
        if (payloadLength + (size_t)headerLength <= 0x10200) {
            memcpy(scratch + headerLength, flow->var9 + position + 2, payloadLength);
            sendto(socket, scratch, payloadLength + (size_t)headerLength, 0,
                   (const struct sockaddr *)client, sizeof(*client));
        }
        position += 2 + payloadLength;
    }
    if (position > 0) {
        if (position > flow->var10) position = flow->var10;
        memmove(flow->var9, flow->var9 + position, flow->var10 - position);
        flow->var10 -= (unsigned int)position;
    }
    return YES;
}

- (BOOL)deliverConeDatagramsForFlow:(VLFlow *)flow from:(uint64_t)from socket:(int)socket client:(const struct sockaddr_in *)client scratch:(uint8_t *)scratch {
    if (flow == NULL || client == NULL || scratch == NULL) return NO;
    size_t offset = (size_t)from;
    for (;;) {
        uint32_t consumed = 0;
        VLXUDPAddress address;
        memset(&address, 0, sizeof(address));
        int hasAddress = 0;
        const uint8_t *payload = NULL;
        int payloadLength = 0;
        if (offset > flow->var10) break;
        int result = VLXUDPReadFrame((const uint8_t *)flow->var9 + offset,
                                     (uint32_t)(flow->var10 - offset),
                                     &consumed, &address, &hasAddress,
                                     &payload, &payloadLength);
        if (result == -5) break;
        if (result != 0) return NO;
        offset += consumed;
        if (payload != NULL) {
            char host[256];
            memset(host, 0, sizeof(host));
            BOOL valid = hasAddress &&
                VLXUDPAddressText(&address, host, sizeof(host));
            uint16_t port;
            if (valid) {
                port = address.port;
            } else {
                strlcpy(host, flow->var3, sizeof(host));
                port = flow->var4;
            }
            int headerLength = OGCoreWriteSOCKSDatagramHeader(scratch, 262, host, port);
            if (headerLength != 0 && (size_t)payloadLength + (size_t)headerLength <= 0x10200) {
                memcpy(scratch + headerLength, payload, (size_t)payloadLength);
                sendto(socket, scratch, (size_t)payloadLength + (size_t)headerLength, 0,
                       (const struct sockaddr *)client, sizeof(*client));
            }
        }
    }
    if (offset != 0) {
        if (offset > flow->var10) offset = flow->var10;
        memmove(flow->var9, flow->var9 + offset, flow->var10 - offset);
        flow->var10 -= (unsigned int)offset;
    }
    return flow->var10 < 0x10200;
}

- (void)closeDatagramFlow:(VLFlow *)flow {
    if (flow == NULL || flow->var5 == 0) return;
    VLLinkClose(&flow->link);
    if (flow->var1 >= 0) close(flow->var1);
    flow->var1 = -1;
    if (flow->var2 != NULL) {
        OGShadowsocksPacketSessionDestroy((OGShadowsocksPacketSession *)flow->var2);
        flow->var2 = NULL;
    }
    flow->var5 = 0;
    flow->var10 = 0;
}

- (void)relayUDPAssociation:(int)controlFd {
    if (self->_config.protocol == 7 && [self->_config isSupported]) {
        [self relayHysteriaAssociation:controlFd];
        return;
    }
    if (![self->_config isSupported]) {
        close(controlFd);
        return;
    }
    uint16_t descriptorPort = 0;
    int descriptorFd = -1;
    VLFlow *flows = NULL;
    uint8_t *scratch = NULL;
    if ([self->_config supportsDatagrams] && self->_config.protocol != 6) {
        descriptorFd = OGCoreOpenSOCKSDatagramSocket(&descriptorPort);
        if (descriptorFd >= 0 && descriptorFd < 1024) {
            flows = calloc(8, sizeof(VLFlow));
            if (flows != NULL) {
                scratch = malloc(0x10200);
                if (scratch == NULL) {
                    free(flows);
                    flows = NULL;
                } else {
                    for (int i = 0; i < 8; i++) {
                        flows[i].link.fd = -1;
                        flows[i].var1 = -1;
                    }
                }
            }
        } else if (descriptorFd >= 0) {
            close(descriptorFd);
            descriptorFd = -1;
        }
    }
    BOOL replied = NO;
    if (flows != NULL && scratch != NULL && controlFd >= 0 && controlFd < 1024 &&
        OGCoreSendSOCKSReply(controlFd, 0, descriptorPort) != 0)
        replied = YES;
    if (replied) {
        struct sockaddr_in clientAddress;
        memset(&clientAddress, 0, sizeof(clientAddress));
        BOOL haveClient = NO;
        double retryAt = 0;
        uint8_t sessionId[8];
        for (int sessionIndex = 0; sessionIndex < 8; sessionIndex++)
            sessionId[sessionIndex] = (uint8_t)arc4random();
        for (;;) {
            if ([self isCancelled]) break;
            fd_set readSet;
            FD_ZERO(&readSet);
            if (controlFd >= 0 && controlFd < FD_SETSIZE) FD_SET(controlFd, &readSet);
            if (descriptorFd >= 0 && descriptorFd < FD_SETSIZE) FD_SET(descriptorFd, &readSet);
            int maxFd = controlFd > descriptorFd ? controlFd : descriptorFd;
            BOOL flowPending[8];
            memset(flowPending, 0, sizeof(flowPending));
            BOOL anyPending = NO;
            for (int i = 0; i < 8; i++) {
                VLFlow *flow = &flows[i];
                if (flow->var5 == 0) continue;
                if (flow->var1 >= 0 && flow->var1 < FD_SETSIZE) {
                    FD_SET(flow->var1, &readSet);
                    if (flow->var1 > maxFd) maxFd = flow->var1;
                }
                if (flow->link.fd >= 0 && flow->link.fd < FD_SETSIZE) {
                    FD_SET(flow->link.fd, &readSet);
                    if (flow->link.fd > maxFd) maxFd = flow->link.fd;
                }
                if (VLLinkPendingAny(&flow->link)) {
                    flowPending[i] = YES;
                    anyPending = YES;
                }
            }
            struct timeval wait = anyPending ? (struct timeval){0, 0}
                                             : (struct timeval){1, 0};
            int ready = select(maxFd + 1, &readSet, NULL, NULL, &wait);
            if (ready < 0) { if (errno == EINTR) continue; break; }
            if (ready == 0 && !anyPending) continue;

            if (controlFd >= 0 && FD_ISSET(controlFd, &readSet)) {
                ssize_t n = recv(controlFd, scratch, 512, 0);
                if (n == 0 || (n < 0 && errno != EINTR && errno != EAGAIN &&
                               errno != EWOULDBLOCK)) break;
            }
            if (descriptorFd >= 0 && FD_ISSET(descriptorFd, &readSet)) {
                for (int count = 0; count < 64; count++) {
                    struct sockaddr_in sender;
                    socklen_t senderLength = sizeof(sender);
                    ssize_t n = recvfrom(descriptorFd, scratch, 0x10200, 0,
                                         (struct sockaddr *)&sender, &senderLength);
                    if (n < 0) break;
                    if (senderLength < sizeof(sender) || sender.sin_family != AF_INET ||
                        sender.sin_addr.s_addr != htonl(INADDR_LOOPBACK))
                        continue;
                    if (!haveClient) {
                        memcpy(&clientAddress, &sender, sizeof(clientAddress));
                        haveClient = YES;
                    } else if (sender.sin_port != clientAddress.sin_port ||
                               sender.sin_addr.s_addr != clientAddress.sin_addr.s_addr) {
                        continue;
                    }
                    OGCoreSOCKSRequest request;
                    memset(&request, 0, sizeof(request));
                    int offset = OGCoreParseSOCKSDatagram(scratch, (size_t)n, &request);
                    if (offset > 0) {
                        VLIdentity identity;
                        memset(&identity, 0, sizeof(identity));
                        strlcpy(identity.var0, request.host, sizeof(identity.var0));
                        identity.var1 = request.port;
                        VLFlow *flow = [self datagramFlowFor:&identity flows:flows
                                                     retryAt:&retryAt];
                        if (flow != NULL &&
                            ![self sendDatagram:(const uint8_t *)scratch + offset
                                         length:(size_t)n - (size_t)offset
                                             to:&identity
                                       identity:(const char *)sessionId flow:flow])
                            [self closeDatagramFlow:flow];
                    }
                }
            }
            for (int i = 0; i < 8; i++) {
                VLFlow *flow = &flows[i];
                if (flow->var5 == 0) continue;
                if (flow->link.transport != NULL) {
                    int timer = VLTransportTimerMillis((VLTransport *)flow->link.transport);
                    if (timer == 0 &&
                        VLTransportTick((VLTransport *)flow->link.transport) == 0) {
                        [self closeDatagramFlow:flow];
                        continue;
                    }
                }
                BOOL readable = NO;
                if (flow->var1 >= 0 && flow->var1 < FD_SETSIZE &&
                    FD_ISSET(flow->var1, &readSet))
                    readable = YES;
                if (flow->link.fd >= 0 && flow->link.fd < FD_SETSIZE &&
                    FD_ISSET(flow->link.fd, &readSet))
                    readable = YES;
                if (!readable && !flowPending[i]) continue;
                if (!haveClient) {
                    [self closeDatagramFlow:flow];
                    continue;
                }
                BOOL keep;
                if (flow->var1 >= 0) {
                    keep = [self receiveSocketDatagramsForFlow:flow socket:descriptorFd
                                                        client:&clientAddress scratch:scratch];
                } else {
                    keep = [self receiveDatagramsForFlow:flow socket:descriptorFd
                                                  client:&clientAddress scratch:scratch];
                }
                if (!keep) [self closeDatagramFlow:flow];
            }
        }
    }
    if (flows != NULL) {
        for (int i = 0; i < 8; i++) {
            [self closeDatagramFlow:&flows[i]];
            free(flows[i].var9);
        }
        free(flows);
    }
    free(scratch);
    if (descriptorFd >= 0) close(descriptorFd);
    if (controlFd >= 0) close(controlFd);
}

- (BOOL)openLink:(VLLink *)link timeout:(NSTimeInterval)timeout failure:(VLProbeResult *)failure {
    int code = 0;
    if (![self openLink:link timeout:timeout vision:[self->_config usesVision]
                  shared:NO failure:&code]) {
        if (failure) *failure = (VLProbeResult)code;
        return NO;
    }
    return YES;
}

- (BOOL)sendHeaderOn:(VLLink *)link host:(NSString *)host port:(uint16_t)port
             payload:(const uint8_t *)payload length:(size_t)payloadLength {
    return [self sendHeaderOn:link host:host port:port command:VLCmdTCP
                      payload:payload length:payloadLength];
}

- (BOOL)sendHeaderOn:(VLLink *)link host:(NSString *)host port:(uint16_t)port
             command:(int)command payload:(const uint8_t *)payload length:(size_t)payloadLength {
    if (self->_config.protocol != 0)
        return [self sendProxyHeaderOn:link host:host port:port command:command
                               payload:payload length:payloadLength];
    VLESSRequest request;
    memset(&request, 0, sizeof(request));
    if (VLParseUUID([_config.uuid UTF8String], request.uuid) != VLESSOk) return NO;
    request.command = (VLCommand)command;

    request.flow = link->vision.active ? "xtls-rprx-vision" : NULL;
    request.destination.port = port;

    struct in_addr v4;
    if (inet_pton(AF_INET, [host UTF8String], &v4) == 1) {
        request.destination.type = VLAddrIPv4;
        memcpy(request.destination.ip, &v4, 4);
    } else if (inet_pton(AF_INET6, [host UTF8String], request.destination.ip) == 1) {
        request.destination.type = VLAddrIPv6;
    } else {
        size_t hostLength = [host lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
        if (!hostLength || hostLength >= sizeof(request.destination.domain)) return NO;
        request.destination.type = VLAddrDomain;
        memcpy(request.destination.domain, [host UTF8String], hostLength + 1);
    }

    uint8_t header[512];
    size_t headerLength = 0;
    if (VLBuildRequest(&request, header, sizeof(header), &headerLength) != VLESSOk) return NO;

    if (payloadLength) {
        size_t cap = headerLength + payloadLength + 16 + 5 + 256;
        uint8_t *joined = malloc(cap);
        if (!joined) return NO;
        memcpy(joined, header, headerLength);
        size_t total = headerLength;
        BOOL ok;
        if (link->vision.active && link->vision.padOut) {
            size_t n = VLVisionFrame(&link->vision, payload, payloadLength,
                                     joined + headerLength, cap - headerLength);
            if (!n) { free(joined); return NO; }
            total += n;
            ok = VLLinkWriteRaw(link, joined, total);
        } else {
            memcpy(joined + headerLength, payload, payloadLength);
            total += payloadLength;
            ok = VLLinkWrite(link, joined, total);
        }
        free(joined);
        return ok;
    }
    return VLLinkWriteRaw(link, header, headerLength);
}

- (VLProbeResult)probeThroughHost:(NSString *)host
                             port:(uint16_t)port
                          timeout:(NSTimeInterval)timeout
                     latencyMillis:(int *)latencyMillis {
    if (![_config isSupported]) return VLProbeUnsupported;
    if (self->_config.protocol != 0 || self->_config.transport != VLTransportTCP)
        return (VLProbeResult)[self runProbeThroughHost:host port:port timeout:timeout latencyMillis:latencyMillis];

    struct timeval start, now;
    gettimeofday(&start, NULL);

    VLLink link;
    VLProbeResult failure = VLProbeNoRoute;
    if (![self openLink:&link timeout:timeout failure:&failure]) return failure;

    NSString *request = [NSString stringWithFormat:
        @"GET /generate_204 HTTP/1.1\r\nHost: %@\r\nUser-Agent: Mozilla/5.0\r\n"
         "Connection: close\r\n\r\n", host];
    const char *requestBytes = [request UTF8String];

    if (![self sendHeaderOn:&link host:host port:port
                    payload:(const uint8_t *)requestBytes length:strlen(requestBytes)]) {
        VLLinkClose(&link);
        return VLProbeRejected;
    }

    struct timeval tv = { (time_t)timeout, 0 };
    setsockopt(link.fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

    uint8_t buffer[4096];
    size_t have = 0;
    size_t headerLength = 0;
    BOOL headerParsed = NO;
    BOOL sawPayload = NO;
    NSTimeInterval deadline = [NSDate timeIntervalSinceReferenceDate] + timeout;
    while (!sawPayload && [NSDate timeIntervalSinceReferenceDate] < deadline) {
        if (have >= sizeof(buffer)) break;
        ssize_t n = VLLinkRead(&link, buffer + have, sizeof(buffer) - have);
        if (n == VL_AGAIN) continue;
        if (n <= 0) break;
        have += (size_t)n;
        if (!headerParsed) {
            VLESSStatus parsed = VLParseResponse(buffer, have, &headerLength);
            if (parsed == VLESSNeedMoreData) continue;
            if (parsed != VLESSOk) { VLLinkClose(&link); return VLProbeRejected; }
            headerParsed = YES;

            memmove(buffer, buffer + headerLength, have - headerLength);
            have -= headerLength;
            ssize_t kept = VLLinkAfterVLESSHeader(&link, buffer, have);
            if (kept < 0) { VLLinkClose(&link); return VLProbeRejected; }
            have = (size_t)kept;
            headerLength = 0;
        }
        if (have >= 12) sawPayload = YES;
    }
    VLLinkClose(&link);
    if (!headerParsed || !sawPayload) {
        NSMutableString *dump = [NSMutableString string];
        for (size_t i = 0; i < have && i < 24; i++) [dump appendFormat:@"%02x ", buffer[i]];
        DLog(@"[vless] %@: заголовок %@, данных %lu (%@)", _config.name,
             headerParsed ? @"принят" : @"не разобран", (unsigned long)have, dump);
        return VLProbeRejected;
    }

    const uint8_t *body = buffer + headerLength;
    size_t bodyLength = have - headerLength;
    if (bodyLength < 12 || memcmp(body, "HTTP/1.", 7) != 0) return VLProbeRejected;
    if (memcmp(body + 9, "204", 3) != 0 && memcmp(body + 9, "200", 3) != 0) {
        DLog(@"[vless] %@: цель ответила «%.*s», путь не сквозной",
             _config.name, (int)MIN(bodyLength, (size_t)15), body);
        return VLProbeRejected;
    }

    gettimeofday(&now, NULL);
    if (latencyMillis) {
        *latencyMillis = (int)((now.tv_sec - start.tv_sec) * 1000 +
                               (now.tv_usec - start.tv_usec) / 1000);
    }
    return VLProbeOK;
}

- (BOOL)relayClient:(int)clientFd host:(NSString *)host port:(uint16_t)port
            okReply:(NSData *)okReply initialData:(NSData *)initialData {
    if (![_config isSupported] || clientFd < 0 || clientFd >= FD_SETSIZE) return NO;
    if (self->_config.protocol == 7)
        return [self relayHysteriaClient:clientFd host:host port:port
                                 okReply:okReply initialData:initialData];
    VLLink link;
    int failure = 0;
    if (![self openLink:&link timeout:10.0 vision:[self->_config usesVision]
                  shared:YES failure:&failure]) return NO;

    if (okReply.length) {
        const uint8_t *reply = okReply.bytes;
        size_t sent = 0;
        while (sent < okReply.length) {
            ssize_t w = OGCoreSocketSend(clientFd, reply + sent, okReply.length - sent);
            if (w > 0) { sent += (size_t)w; continue; }
            if (w < 0 && errno == EINTR) continue;
            break;
        }
        if (sent < okReply.length) { VLLinkClose(&link); return NO; }
    }

    uint8_t first[4096];
    const uint8_t *firstBytes = first;
    size_t firstLength = 0;
    if (initialData.length) {
        firstBytes = initialData.bytes;
        firstLength = initialData.length;
    } else {
        struct timeval tv = { 5, 0 };
        setsockopt(clientFd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        ssize_t n = recv(clientFd, first, sizeof(first), 0);
        firstLength = n > 0 ? (size_t)n : 0;
        tv.tv_sec = 0;
        setsockopt(clientFd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    }

    if (![self sendHeaderOn:&link host:host port:port
                    payload:firstBytes length:firstLength]) {
        VLLinkClose(&link);
        close(clientFd);
        return YES;
    }

    char forwarded = 0;
    char delivered = 0;
    [self relayClient:clientFd overLink:&link forwarded:&forwarded delivered:&delivered];
    [self noteClosingLink:&link];
    VLLinkClose(&link);
    close(clientFd);
    return YES;
}


@end
