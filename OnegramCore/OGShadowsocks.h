#ifndef OG_SHADOWSOCKS_H
#define OG_SHADOWSOCKS_H

#include "OGProxy.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OGShadowsocksPacketSession OGShadowsocksPacketSession;

int OGShadowsocksMethodFromName(const char *name, int *method);
int OGShadowsocksValidateOptions(void *options);

OGShadowsocksPacketSession *OGShadowsocksPacketSessionCreate(const void *options);
void OGShadowsocksPacketSessionDestroy(OGShadowsocksPacketSession *session);
int OGShadowsocksPacketSeal(OGShadowsocksPacketSession *session, const char *host,
                            int port, const void *payload, size_t length,
                            OGProxyBuffer *output);
int OGShadowsocksPacketOpen(OGShadowsocksPacketSession *session, const void *bytes,
                            unsigned int length, OGProxyBuffer *output);

#ifdef __cplusplus
}
#endif

#endif
