#ifndef TG_LEGACY_TL_TLCHATREACTIONS_H
#define TG_LEGACY_TL_TLCHATREACTIONS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLChatReactions : NSObject <TLObject>


@end

@interface TLChatReactions$chatReactionsAll : TLChatReactions

@property (nonatomic) int32_t flags;

@end

@interface TLChatReactions$chatReactionsNone : TLChatReactions


@end

@interface TLChatReactions$chatReactionsSome : TLChatReactions

@property (nonatomic, retain) NSArray *reactions;

@end

#endif
