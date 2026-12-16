#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEANTISPAM_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEANTISPAM_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_toggleAntiSpam : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) bool enabled;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleAntiSpam$channels_toggleAntiSpam : TLRPCchannels_toggleAntiSpam


@end

#endif
