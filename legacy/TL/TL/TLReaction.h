#ifndef TG_LEGACY_TL_TLREACTION_H
#define TG_LEGACY_TL_TLREACTION_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLReaction : NSObject <TLObject>


@end

@interface TLReaction$reactionCustomEmoji : TLReaction

@property (nonatomic) int64_t document_id;

@end

@interface TLReaction$reactionEmoji : TLReaction

@property (nonatomic, retain) NSString *emoticon;

@end

@interface TLReaction$reactionEmpty : TLReaction


@end

@interface TLReaction$reactionPaid : TLReaction


@end

#endif
