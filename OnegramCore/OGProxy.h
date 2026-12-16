#ifndef OG_PROXY_H
#define OG_PROXY_H

#include <stddef.h>
#include <stdint.h>
#include <sys/socket.h>
#include <sys/types.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    uint8_t *bytes;
    unsigned int length;
    unsigned int capacity;
} OGProxyBuffer;

typedef struct {
    int kind;
    char password[512];
    int method;
    uint8_t uuid[16];
    int vmessSecurity;
} OGProxyOptions;

typedef struct OGProxyCodec OGProxyCodec;

typedef struct {
    void *context;
    ssize_t (*read)(void *context, void *bytes, size_t length);
    int (*write)(void *context, const void *bytes, size_t length);
    int (*ready)(void *context);
    int (*descriptor)(void *context);
} OGProxyIO;

int OGProxyBufferAppend(OGProxyBuffer *buffer, const void *bytes, size_t length);
unsigned int OGProxyBufferConsume(OGProxyBuffer *buffer, unsigned int length);
int OGProxyBufferFree(OGProxyBuffer *buffer);

int OGProxyWriteAddress(uint8_t *buffer, unsigned int capacity, const char *host,
                        uint16_t port, int includePort, uint8_t ipv4Type,
                        uint8_t domainType, uint8_t ipv6Type);

OGProxyCodec *OGProxyCodecCreate(const OGProxyOptions *options, int udpMode,
                                 const char *host, uint16_t port);
int OGProxyCodecEncode(OGProxyCodec *codec, const void *bytes, size_t length,
                       OGProxyBuffer *output);
int OGProxyCodecDecode(OGProxyCodec *codec, const void *bytes, size_t length,
                       OGProxyBuffer *output);
int OGProxyCodecEnded(const OGProxyCodec *codec);
void OGProxyCodecDestroy(OGProxyCodec *codec);

int OGProxySOCKSConnect(const OGProxyIO *io, const char *username,
                        const char *password, int udpMode, const char *host,
                        uint16_t port, char *outHost, socklen_t outHostSize,
                        uint16_t *outPort);
int OGProxyHTTPConnect(const OGProxyIO *io, const char *username,
                       const char *password, const char *host, uint16_t port);

#ifdef __cplusplus
}
#endif

#endif
