#import "OGPluginRequestInterceptor.h"

#if OG_PLUGINS_AVAILABLE

#import "../submodules/MtProtoKit/MTProtoKit/MTRequest.h"
#import "../submodules/MtProtoKit/MTProtoKit/MTRpcError.h"

#import "OGPluginHooks.h"

@interface OGPluginRequestInterceptor ()
{
    int _account;
}

@end

@implementation OGPluginRequestInterceptor

- (instancetype)initWithAccount:(int)account
{
    self = [super init];
    if (self != nil)
        _account = account;
    return self;
}

- (int)account
{
    return _account;
}

- (bool)requestInterceptorShouldSendRequest:(MTRequest *)request
{
    NSData *payload = request.payload;
    if (!OGPluginHooksWantsPayload(OGPluginHookKindRequest, payload))
        return true;
    OGPluginHookOutcome *outcome = OGPluginHooksProcessRequest(self.account, payload);
    if (outcome.action == OGPluginHookActionCancel)
        return false;
    if (outcome.action == OGPluginHookActionReplace && outcome.data != nil)
        [request setPayload:outcome.data metadata:request.metadata responseParser:request.responseParser];
    return true;
}

- (bool)requestInterceptor:(MTRequest *)request completedWithData:(NSData *)data error:(MTRpcError *)error replacementData:(NSData *__autoreleasing *)replacementData replacementError:(MTRpcError *__autoreleasing *)replacementError
{
    NSData *payload = request.payload;
    if (!OGPluginHooksWantsPayload(OGPluginHookKindRequest, payload) && !(data != nil && OGPluginHooksWantsPayload(OGPluginHookKindUpdates, data)))
        return true;
    OGPluginHookOutcome *outcome = OGPluginHooksProcessResponse(self.account, payload, data, error.errorCode, error.errorDescription);
    if (outcome.action == OGPluginHookActionCancel)
        return false;
    if (outcome.action == OGPluginHookActionReplace)
    {
        if (outcome.data != nil && replacementData != NULL)
            *replacementData = outcome.data;
        else if (outcome.errorDescription != nil && replacementError != NULL)
            *replacementError = [[MTRpcError alloc] initWithErrorCode:outcome.errorCode errorDescription:outcome.errorDescription];
    }
    return true;
}

@end

#endif
