#ifndef OG_CORE_SOCKET_H
#define OG_CORE_SOCKET_H

#include "OGCoreSOCKS.h"
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

#ifdef __cplusplus
extern "C" {
#endif

int OGCoreSocketPrepare(int fd);
int OGCoreSocketDuplicate(int fd);
ssize_t OGCoreSocketSend(int fd, const void *bytes, size_t size);
const char *OGCoreSocketRevision(void);

int OGCoreSocketResolve(const char *host, uint16_t port, double timeout,
                        void *addresses, int maximum, int *status);
int OGCoreSocketConnect(const char *host, uint16_t port, double timeout,
                        int *failure, int *elapsed);
int OGCoreSocketEcho(const char *host, double timeout);
int OGCoreSocketNetworkGeneration(void);
int OGCoreSocketPreferredFamily(const char *host);
int OGCoreSocketRememberFamily(const char *host, int family);
int OGCoreSocketOrderAddresses(void *addresses, int count, int family);

int OGCoreOpenSOCKSDatagramSocket(uint16_t *port);
int OGCoreParseSOCKSDatagram(const void *datagram, size_t length,
                             OGCoreSOCKSRequest *request);
int OGCoreWriteSOCKSDatagramHeader(uint8_t *buffer, unsigned int capacity,
                                   const char *host, uint16_t port);
int OGCoreSendSOCKSReply(int fd, int reply, uint16_t port);
void *OGCoreSetLogSink(void *sink);

#ifdef __cplusplus
}
#endif

#endif
