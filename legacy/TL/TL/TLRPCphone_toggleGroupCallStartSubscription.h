#ifndef TG_LEGACY_TL_TLRPCPHONE_TOGGLEGROUPCALLSTARTSUBSCRIPTION_H
#define TG_LEGACY_TL_TLRPCPHONE_TOGGLEGROUPCALLSTARTSUBSCRIPTION_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLUpdates;

@interface TLRPCphone_toggleGroupCallStartSubscription : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic) bool subscribed;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_toggleGroupCallStartSubscription$phone_toggleGroupCallStartSubscription : TLRPCphone_toggleGroupCallStartSubscription


@end

#endif
