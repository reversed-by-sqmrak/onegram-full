#ifndef TG_LEGACY_TL_TLACCOUNT_EMOJISTATUSES_H
#define TG_LEGACY_TL_TLACCOUNT_EMOJISTATUSES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLaccount_EmojiStatuses : NSObject <TLObject>


@end

@interface TLaccount_EmojiStatuses$account_emojiStatuses : TLaccount_EmojiStatuses

@property (nonatomic) int64_t n_hash;
@property (nonatomic, retain) NSArray *statuses;

@end

@interface TLaccount_EmojiStatuses$account_emojiStatusesNotModified : TLaccount_EmojiStatuses


@end

#endif
