#ifndef TG_LEGACY_TL_TLRPCCHANNELS_UPDATEEMOJISTATUS_H
#define TG_LEGACY_TL_TLRPCCHANNELS_UPDATEEMOJISTATUS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLEmojiStatus;
@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_updateEmojiStatus : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic, retain) TLEmojiStatus *emoji_status;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_updateEmojiStatus$channels_updateEmojiStatus : TLRPCchannels_updateEmojiStatus


@end

#endif
