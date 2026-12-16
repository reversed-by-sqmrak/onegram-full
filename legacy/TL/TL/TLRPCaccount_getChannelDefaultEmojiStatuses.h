#ifndef TG_LEGACY_TL_TLRPCACCOUNT_GETCHANNELDEFAULTEMOJISTATUSES_H
#define TG_LEGACY_TL_TLRPCACCOUNT_GETCHANNELDEFAULTEMOJISTATUSES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLaccount_EmojiStatuses;

@interface TLRPCaccount_getChannelDefaultEmojiStatuses : TLMetaRpc

@property (nonatomic) int64_t n_hash;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCaccount_getChannelDefaultEmojiStatuses$account_getChannelDefaultEmojiStatuses : TLRPCaccount_getChannelDefaultEmojiStatuses


@end

#endif
