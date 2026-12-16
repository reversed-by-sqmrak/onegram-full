#ifndef TG_LEGACY_TL_TLRPCCHANNELS_UPDATECOLOR_H
#define TG_LEGACY_TL_TLRPCCHANNELS_UPDATECOLOR_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_updateColor : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) int32_t color;
@property (nonatomic) int64_t background_emoji_id;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_updateColor$channels_updateColor : TLRPCchannels_updateColor


@end

#endif
