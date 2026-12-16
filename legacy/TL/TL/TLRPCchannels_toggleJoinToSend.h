#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEJOINTOSEND_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEJOINTOSEND_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_toggleJoinToSend : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) bool enabled;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleJoinToSend$channels_toggleJoinToSend : TLRPCchannels_toggleJoinToSend


@end

#endif
