#ifndef TG_LEGACY_TL_TLRPCCHANNELS_SETEMOJISTICKERS_H
#define TG_LEGACY_TL_TLRPCCHANNELS_SETEMOJISTICKERS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLInputStickerSet;

@interface TLRPCchannels_setEmojiStickers : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic, retain) TLInputStickerSet *stickerset;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_setEmojiStickers$channels_setEmojiStickers : TLRPCchannels_setEmojiStickers


@end

#endif
