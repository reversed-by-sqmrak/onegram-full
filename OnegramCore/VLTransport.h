#ifndef OG_VL_TRANSPORT_H
#define OG_VL_TRANSPORT_H

#include <stddef.h>
#include <stdint.h>

#include "OGCoreH2.h"
#include "VLMux.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct VLTransport VLTransport;
typedef VLTransport VLHTTPTransport;

typedef int (*VLTransportSplitBuilder)(void *context, OGCoreH2Callbacks *callbacks);
typedef int (*VLTransportMuxBuilder)(void *context, int download,
                                     OGCoreH2Callbacks *callbacks);

VLTransport *VLTransportCreate(const void *options, const OGCoreH2Callbacks *callbacks,
                               VLTransportSplitBuilder splitBuilder, void *splitContext);
VLTransport *VLTransportCreateSplit(const void *uploadOptions, const void *downloadOptions,
                                    const OGCoreH2Callbacks *callbacks,
                                    const OGCoreH2Callbacks *splitCallbacks,
                                    VLTransportSplitBuilder splitBuilder, void *splitContext);
VLTransport *VLTransportCreatePooled(const void *uploadOptions, const void *downloadOptions,
                                     VLMuxPool *uploadPool, VLMuxPool *downloadPool,
                                     VLTransportMuxBuilder muxBuilder, void *muxContext,
                                     int *failure);
void VLTransportDestroy(VLTransport *transport);
int VLTransportDescriptor(VLTransport *transport);
int VLTransportPending(VLTransport *transport);
size_t VLTransportRead(VLTransport *transport, void *buffer, size_t capacity);
int VLTransportTick(VLTransport *transport);
int VLTransportTimerMillis(VLTransport *transport);
int VLTransportWrite(VLTransport *transport, const void *data, size_t length);

#ifdef __cplusplus
}
#endif

#endif
