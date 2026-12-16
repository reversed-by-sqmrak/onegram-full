#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEJOINREQUEST_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEJOINREQUEST_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLInputUser;
@class TLUpdates;

@interface TLRPCchannels_toggleJoinRequest : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) bool enabled;
@property (nonatomic, retain) TLInputUser *guard_bot;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleJoinRequest$channels_toggleJoinRequest : TLRPCchannels_toggleJoinRequest


@end

#endif
