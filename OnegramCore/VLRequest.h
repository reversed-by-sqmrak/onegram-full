#ifndef OG_VL_REQUEST_H
#define OG_VL_REQUEST_H

#include <stddef.h>
#include <stdint.h>

#include "OGCoreH2.h"

/* layout mirrors VLTransportOptions from VLESSConfig.h without importing
   the Objective-C header into C translation units */
typedef struct {
    int kind;
    int secure;
    int useHTTP11;
    char authority[256];
    char path[1024];
    char query[1024];
    char userAgent[512];
    char headerNames[16][64];
    char headerValues[16][512];
    int headerCount;
    char grpcPath[1024];
    int mode;
    struct { int low, high; } paddingBytes;
    int paddingObfsMode;
    int paddingPlacement;
    char paddingKey[64];
    char paddingHeader[64];
    int paddingMethod;
    int noGRPCHeader;
    struct { int low, high; } postChunkBytes;
    char uploadMethod[16];
    int sessionPlacement;
    char sessionKey[64];
    char sessionTable[128];
    struct { int low, high; } sessionLength;
    int sequencePlacement;
    char sequenceKey[64];
    int dataPlacement;
    char dataKey[64];
    struct { int low, high; } postChunkSize;
    struct { int low, high; } postIntervalMs;
    int keepAlivePeriod;
    int healthCheckTimeout;
    unsigned int initialWindow;
    struct {
        struct { int low, high; } maxConcurrency;
        struct { int low, high; } maxConnections;
        struct { int low, high; } maxReuse;
        struct { int low, high; } maxRequests;
        struct { int low, high; } maxReusable;
        int keepAlive;
        int healthCheck;
        int permitWithoutStream;
        unsigned int window;
    } xmux;
} VLTransportOptionsC;

typedef char VLTransportOptionsCSizeCheck[(sizeof(VLTransportOptionsC) == 0x356C) ? 1 : -1];

typedef struct {
    char *data;
    size_t length;
    size_t capacity;
    int error;
} VLString;

typedef struct {
    char name[64];
    char *value;
} VLRequestHeader;

typedef struct {
    char method[16];
    VLString path;
    VLString cookie;
    VLRequestHeader headers[48];
    int headerCount;
    int error;
} VLRequest;

typedef struct {
    int state;
    char header[16384];
    int headerLength;
    char line[128];
    int lineLength;
    int status;
    int64_t remaining;
} VLHTTPResponseState;

typedef int (*VLHTTPDataCallback)(void *context, const void *data, size_t length);

void VLRequestClear(VLRequest *request);
void VLRequestFree(VLRequest *request);
int VLRequestSetHeader(VLRequest *request, const char *name, const char *value);
int VLRequestHasHeader(const VLRequest *request, const char *name);
int VLRequestBuild(const VLTransportOptionsC *options, VLRequest *request,
                   const char *method, const char *session, const char *sequence,
                   int upload, const void *body, size_t bodyLength);

int VLHTTPWriteRequest(const OGCoreH2Callbacks *callbacks, const VLRequest *request,
                       const char *authority, const char *extraHeaders,
                       const void *body, size_t bodyLength);
int VLHTTPWriteChunk(const OGCoreH2Callbacks *callbacks, const void *data, size_t length);

const char *VLUserAgentChrome(void);
const char *VLUserAgentFirefox(void);
const char *VLUserAgentEdge(void);

void VLHTTPResponseReset(VLHTTPResponseState *state);
size_t VLHTTPResponseParse(VLHTTPResponseState *state, const uint8_t *data, size_t length,
                           VLHTTPDataCallback callback, void *context, int *error);

#endif
