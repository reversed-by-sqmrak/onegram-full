#ifndef TG_LEGACY_TL_TLRPCCHANNELS_SETBOOSTSTOUNBLOCKRESTRICTIONS_H
#define TG_LEGACY_TL_TLRPCCHANNELS_SETBOOSTSTOUNBLOCKRESTRICTIONS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_setBoostsToUnblockRestrictions : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) int32_t boosts;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_setBoostsToUnblockRestrictions$channels_setBoostsToUnblockRestrictions : TLRPCchannels_setBoostsToUnblockRestrictions


@end

#endif
