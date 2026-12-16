#ifndef OG_VL_MUX_H
#define OG_VL_MUX_H

#include <stddef.h>
#include <stdint.h>

#include "OGCoreH2.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    int maxConcurrencyLow;
    int maxConcurrencyHigh;
    int maxConnectionsLow;
    int maxConnectionsHigh;
    int maxReuseLow;
    int maxReuseHigh;
    int maxRequestsLow;
    int maxRequestsHigh;
    int maxReusableLow;
    int maxReusableHigh;
    int keepAlivePeriod;
    int keepAliveTimeout;
    int permitWithoutStream;
    int initialWindow;
} VLMuxLimits;

typedef struct VLMuxPool VLMuxPool;
typedef struct VLMuxClient VLMuxClient;
typedef struct VLMuxStream VLMuxStream;

VLMuxLimits *VLMuxDefaultLimits(VLMuxLimits *limits);

VLMuxPool *VLMuxPoolShared(const char *name, const VLMuxLimits *limits);
int VLMuxPoolRelease(VLMuxPool *pool);
int VLMuxPoolClassic(VLMuxPool *pool);
int VLMuxPoolSetClassic(VLMuxPool *pool);
VLMuxClient *VLMuxPoolAcquire(VLMuxPool *pool, int *isNew);

int VLMuxClientAttach(VLMuxClient *client, const OGCoreH2Callbacks *callbacks);
int VLMuxClientAbandon(VLMuxClient *client);
int VLMuxClientAwait(VLMuxClient *client);
int VLMuxClientRelease(VLMuxClient *client);
int VLMuxClientSpend(VLMuxClient *client);

VLMuxStream *VLMuxOpen(VLMuxClient *client, VLMuxStream *exchange,
                       const char *const *headers, int headerCount, int endStream);
int VLMuxPost(VLMuxClient *client, VLMuxStream *parent,
              const char *const *headers, int headerCount,
              const void *data, size_t dataLength);
int VLMuxSend(VLMuxStream *stream, const void *data, size_t length, int endStream);
int VLMuxReceive(VLMuxStream *stream, void *buffer, size_t capacity);
int VLMuxStatus(VLMuxStream *stream);
int VLMuxGRPCStatus(VLMuxStream *stream);
int VLMuxDescriptor(VLMuxStream *stream);
void VLMuxClose(VLMuxStream *stream);

#ifdef __cplusplus
}
#endif

#endif
