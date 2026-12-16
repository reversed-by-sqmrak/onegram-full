#ifndef TG_LEGACY_TL_TLEMOJISTATUS_H
#define TG_LEGACY_TL_TLEMOJISTATUS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLEmojiStatus : NSObject <TLObject>


@end

@interface TLEmojiStatus$emojiStatus : TLEmojiStatus

@property (nonatomic) int32_t flags;
@property (nonatomic) int64_t document_id;
@property (nonatomic) int32_t until;

@end

@interface TLEmojiStatus$emojiStatusCollectible : TLEmojiStatus

@property (nonatomic) int32_t flags;
@property (nonatomic) int64_t collectible_id;
@property (nonatomic) int64_t document_id;
@property (nonatomic, retain) NSString *title;
@property (nonatomic, retain) NSString *slug;
@property (nonatomic) int64_t pattern_document_id;
@property (nonatomic) int32_t center_color;
@property (nonatomic) int32_t edge_color;
@property (nonatomic) int32_t pattern_color;
@property (nonatomic) int32_t text_color;
@property (nonatomic) int32_t until;

@end

@interface TLEmojiStatus$emojiStatusEmpty : TLEmojiStatus


@end

@interface TLEmojiStatus$inputEmojiStatusCollectible : TLEmojiStatus

@property (nonatomic) int32_t flags;
@property (nonatomic) int64_t collectible_id;
@property (nonatomic) int32_t until;

@end

#endif
