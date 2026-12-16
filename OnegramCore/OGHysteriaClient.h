#ifndef OG_HYSTERIA_CLIENT_H
#define OG_HYSTERIA_CLIENT_H

#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OGHysteriaClient OGHysteriaClient;

/* layout matches the configuration built by the VLESS hysteria client
 * before it calls OGHysteriaClientCreate */
typedef struct {
    char host[256];
    uint16_t port;
    char sni[256];
    char password[512];
    uint16_t reserved;
    int allowInsecure;
    int pinnedValid;
    uint8_t pinned[32];
    int rememberedValid;
    uint8_t remembered[32];
    char obfsPassword[256];
    uint16_t hopPorts[16][2];
    int hopCount;
    int hopInterval;
    const char *caPem; /* trust bundle built once by the VLESS client */
} OGHysteriaClientConfig;

OGHysteriaClient *OGHysteriaClientCreate(const OGHysteriaClientConfig *config,
                                         int *certificateInfo,
                                         char *errorText, size_t errorTextLength);
void OGHysteriaClientRetain(OGHysteriaClient *client);
void OGHysteriaClientRelease(OGHysteriaClient *client);
void OGHysteriaClientClose(OGHysteriaClient *client);
int OGHysteriaClientAlive(OGHysteriaClient *client);

void *OGHysteriaTCPStart(OGHysteriaClient *client, int fd, const char *host,
                         int port, const void *bytes, size_t length);
int OGHysteriaTCPWait(void *stream);

void *OGHysteriaUDPOpen(OGHysteriaClient *client);
int OGHysteriaUDPDescriptor(void *association);
int OGHysteriaUDPSend(void *association, const char *host, int port,
                      const void *bytes, size_t length);
void OGHysteriaUDPClose(void *association);

#ifdef __cplusplus
}
#endif

#endif
