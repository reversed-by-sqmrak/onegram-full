#import "TGBoostSignals.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"
#import "TGUserDataRequestBuilder.h"
#import "TLRPCpremium_getBoostsList.h"
#import "TLRPCpremium_getBoostsStatus.h"

@implementation TGBoostSignals

+ (SSignal *)boostsStatusForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCpremium_getBoostsStatus *request = [[TLRPCpremium_getBoostsStatus$premium_getBoostsStatus alloc] init];
    request.peer = [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
    return [[TGTelegramNetworking instance] requestSignal:request];
}

+ (SSignal *)boostsListForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash offset:(NSString *)offset limit:(int32_t)limit
{
    TLRPCpremium_getBoostsList *request = [[TLRPCpremium_getBoostsList$premium_getBoostsList alloc] init];
    request.peer = [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
    request.offset = offset != nil ? offset : @"";
    request.limit = limit;
    return [[[TGTelegramNetworking instance] requestSignal:request] map:^id(TLpremium_BoostsList *result)
    {
        [TGUserDataRequestBuilder executeUserDataUpdate:result.users];
        return result;
    }];
}

@end
