#ifndef OG_MASQUE_CLIENT_H
#define OG_MASQUE_CLIENT_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OGMASQUEClient OGMASQUEClient;
typedef struct OGMASQUEClientConfig OGMASQUEClientConfig;

struct OGMASQUEClientConfig {
    int transport;
    const char *endpoint;
    uint16_t port;
    uint16_t reserved;
    const char *serverName;
    const char *tlsName;
    void *tlsKey;
    const void *certificate;
    uint32_t certificateLength;
    const void *peerPublicKey;
    uint32_t peerPublicKeyLength;
    void (*onPacket)(void *context, const void *bytes, size_t length);
    void *context;
};

OGMASQUEClient *OGMASQUEClientCreate(const OGMASQUEClientConfig *config,
                                     int *status, char *errorText,
                                     size_t errorTextLength);
unsigned int OGMASQUEClientPacketLimit(OGMASQUEClient *client);
int OGMASQUEClientAlive(OGMASQUEClient *client);
int OGMASQUEClientFailure(OGMASQUEClient *client, char *errorText,
                          size_t errorTextLength);
int OGMASQUEClientSend(OGMASQUEClient *client, const void *bytes, size_t length);
void OGMASQUEClientClose(OGMASQUEClient *client);

#ifdef __cplusplus
}
#endif

#endif
