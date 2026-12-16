#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLESLOWMODE_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLESLOWMODE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_toggleSlowMode : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) int32_t seconds;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleSlowMode$channels_toggleSlowMode : TLRPCchannels_toggleSlowMode


@end

#endif
