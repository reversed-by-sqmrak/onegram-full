#import <Foundation/Foundation.h>

#import "../submodules/LegacyComponents/LegacyComponents/PSCoding.h"

@class TLChatReactions;
@class PSKeyValueCoder;

@interface TGChatReactionSettings : NSObject <PSCoding>

@property (nonatomic, readonly) int32_t mode;
@property (nonatomic, readonly) bool allowCustom;
@property (nonatomic, strong, readonly) NSArray *emojis;
@property (nonatomic, strong, readonly) NSArray *customEmojiIds;
@property (nonatomic, readonly) int32_t limit;
@property (nonatomic, readonly) bool paidEnabled;

- (instancetype)initWithMode:(int32_t)mode allowCustom:(bool)allowCustom emojis:(NSArray *)emojis customEmojiIds:(NSArray *)customEmojiIds limit:(int32_t)limit paidEnabled:(bool)paidEnabled;

- (instancetype)initWithTL:(TLChatReactions *)reactions limit:(int32_t)limit paidEnabled:(bool)paidEnabled;
- (TLChatReactions *)tlReactions;

- (instancetype)initWithKeyValueCoder:(PSKeyValueCoder *)coder;
- (void)encodeWithKeyValueCoder:(PSKeyValueCoder *)coder;

@end
