#import "TGChatReactionSettings.h"

#import "../submodules/LegacyComponents/LegacyComponents/PSKeyValueCoder.h"
#import "TLChatReactions.h"
#import "TLReaction.h"

@implementation TGChatReactionSettings

- (instancetype)initWithMode:(int32_t)mode allowCustom:(bool)allowCustom emojis:(NSArray *)emojis customEmojiIds:(NSArray *)customEmojiIds limit:(int32_t)limit paidEnabled:(bool)paidEnabled
{
    self = [super init];
    if (self != nil)
    {
        _mode = mode;
        _allowCustom = allowCustom;
        _emojis = emojis ?: @[];
        _customEmojiIds = customEmojiIds ?: @[];
        _limit = limit;
        _paidEnabled = paidEnabled;
    }
    return self;
}

- (instancetype)initWithTL:(TLChatReactions *)reactions limit:(int32_t)limit paidEnabled:(bool)paidEnabled
{
    NSMutableArray *emojis = [[NSMutableArray alloc] init];
    NSMutableArray *customEmojiIds = [[NSMutableArray alloc] init];
    int32_t mode = 0;
    bool allowCustom = false;

    if ([reactions isKindOfClass:[TLChatReactions$chatReactionsAll class]])
    {
        mode = 1;
        allowCustom = (((TLChatReactions$chatReactionsAll *)reactions).flags & 1) != 0;
    }
    else if ([reactions isKindOfClass:[TLChatReactions$chatReactionsSome class]])
    {
        mode = 2;
        for (TLReaction *reaction in ((TLChatReactions$chatReactionsSome *)reactions).reactions)
        {
            if ([reaction isKindOfClass:[TLReaction$reactionEmoji class]])
            {
                NSString *emoticon = ((TLReaction$reactionEmoji *)reaction).emoticon;
                if (emoticon.length != 0 && ![emojis containsObject:emoticon])
                    [emojis addObject:emoticon];
            }
            else if ([reaction isKindOfClass:[TLReaction$reactionCustomEmoji class]])
            {
                [customEmojiIds addObject:@(((TLReaction$reactionCustomEmoji *)reaction).document_id)];
            }
        }
    }

    return [self initWithMode:mode allowCustom:allowCustom emojis:emojis customEmojiIds:customEmojiIds limit:limit paidEnabled:paidEnabled];
}

- (TLChatReactions *)tlReactions
{
    if (_mode == 2)
    {
        NSMutableArray *reactions = [[NSMutableArray alloc] init];
        for (NSString *emoticon in _emojis)
        {
            TLReaction$reactionEmoji *reaction = [[TLReaction$reactionEmoji alloc] init];
            reaction.emoticon = emoticon;
            [reactions addObject:reaction];
        }
        for (NSNumber *documentId in _customEmojiIds)
        {
            TLReaction$reactionCustomEmoji *reaction = [[TLReaction$reactionCustomEmoji alloc] init];
            reaction.document_id = documentId.longLongValue;
            [reactions addObject:reaction];
        }
        TLChatReactions$chatReactionsSome *some = [[TLChatReactions$chatReactionsSome alloc] init];
        some.reactions = reactions;
        return some;
    }
    else if (_mode == 1)
    {
        TLChatReactions$chatReactionsAll *all = [[TLChatReactions$chatReactionsAll alloc] init];
        all.flags = _allowCustom ? 1 : 0;
        return all;
    }
    return [[TLChatReactions$chatReactionsNone alloc] init];
}

- (instancetype)initWithKeyValueCoder:(PSKeyValueCoder *)coder
{
    int32_t mode = [coder decodeInt32ForCKey:"m"];
    bool allowCustom = [coder decodeInt32ForCKey:"c"] != 0;
    NSString *emojisString = [coder decodeStringForCKey:"e"];
    NSMutableArray *emojis = [[NSMutableArray alloc] init];
    for (NSString *emoticon in [emojisString componentsSeparatedByString:@"\n"])
    {
        if (emoticon.length != 0)
            [emojis addObject:emoticon];
    }

    NSData *customEmojiData = [coder decodeDataCorCKey:"ce"];
    NSMutableArray *customEmojiIds = [[NSMutableArray alloc] init];
    const uint8_t *bytes = customEmojiData.bytes;
    NSUInteger length = customEmojiData.length;
    NSUInteger offset = 0;
    while (offset + 8 <= length)
    {
        int64_t value = 0;
        memcpy(&value, bytes + offset, 8);
        [customEmojiIds addObject:@(value)];
        offset += 8;
    }

    int32_t limit = [coder decodeInt32ForCKey:"l"];
    bool paidEnabled = [coder decodeInt32ForCKey:"p"] != 0;
    return [self initWithMode:mode allowCustom:allowCustom emojis:emojis customEmojiIds:customEmojiIds limit:limit paidEnabled:paidEnabled];
}

- (void)encodeWithKeyValueCoder:(PSKeyValueCoder *)coder
{
    [coder encodeInt32:_mode forCKey:"m"];
    [coder encodeInt32:_allowCustom forCKey:"c"];
    [coder encodeString:[_emojis componentsJoinedByString:@"\n"] forCKey:"e"];

    NSMutableData *customEmojiData = [[NSMutableData alloc] init];
    for (NSNumber *documentId in _customEmojiIds)
    {
        int64_t value = documentId.longLongValue;
        [customEmojiData appendBytes:&value length:8];
    }
    [coder encodeData:customEmojiData forCKey:"ce"];
    [coder encodeInt32:_limit forCKey:"l"];
    [coder encodeInt32:_paidEnabled forCKey:"p"];
}

- (BOOL)isEqual:(id)object
{
    if (![object isKindOfClass:[TGChatReactionSettings class]])
        return NO;
    TGChatReactionSettings *settings = (TGChatReactionSettings *)object;
    return _mode == settings.mode && _allowCustom == settings.allowCustom && [_emojis isEqualToArray:settings.emojis] && [_customEmojiIds isEqualToArray:settings.customEmojiIds] && _limit == settings.limit && _paidEnabled == settings.paidEnabled;
}

- (NSUInteger)hash
{
    return (NSUInteger)_emojis.count ^ (NSUInteger)_mode;
}

@end
