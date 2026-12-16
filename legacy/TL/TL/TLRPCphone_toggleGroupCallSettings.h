#ifndef TG_LEGACY_TL_TLRPCPHONE_TOGGLEGROUPCALLSETTINGS_H
#define TG_LEGACY_TL_TLRPCPHONE_TOGGLEGROUPCALLSETTINGS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLUpdates;

@interface TLRPCphone_toggleGroupCallSettings : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic) bool join_muted;
@property (nonatomic) bool messages_enabled;
@property (nonatomic) int64_t send_paid_messages_stars;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_toggleGroupCallSettings$phone_toggleGroupCallSettings : TLRPCphone_toggleGroupCallSettings


@end

#endif
