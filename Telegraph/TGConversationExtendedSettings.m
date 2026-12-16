#import "TGConversationExtendedSettings.h"

#import "../submodules/LegacyComponents/LegacyComponents/PSKeyValueCoder.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGStickerPackReference.h"
#import "TGChatReactionSettings.h"
#import "TLChatFull.h"
#import "TLChatReactions.h"
#import "TLStickerSet.h"

@protocol TGConversationExtendedSettingsFull <NSObject>

@property (nonatomic, readonly) int32_t flags;
@property (nonatomic, readonly) int32_t flags2;
@property (nonatomic, readonly) bool canViewParticipants;
@property (nonatomic, readonly) bool can_set_username;
@property (nonatomic, readonly) int64_t linked_chat_id;
@property (nonatomic, readonly) int32_t slowmode_seconds;
@property (nonatomic, readonly) int32_t slowmode_next_send_date;
@property (nonatomic, readonly) int32_t stats_dc;
@property (nonatomic, readonly) int32_t ttl_period;
@property (nonatomic, readonly) int32_t requests_pending;
@property (nonatomic, readonly) NSArray *recent_requesters;
@property (nonatomic, readonly) id available_reactions;
@property (nonatomic, readonly) int32_t reactions_limit;
@property (nonatomic, readonly) int32_t boosts_applied;
@property (nonatomic, readonly) int32_t boosts_unrestrict;
@property (nonatomic, readonly) id emojiset;

@end

@implementation TGConversationExtendedSettings

+ (TGConversationExtendedSettings *)settingsWithChannelFull:(TLChatFull *)channelFullValue
{
    id<TGConversationExtendedSettingsFull> channelFull = (id<TGConversationExtendedSettingsFull>)channelFullValue;
    uint32_t flags = channelFull.flags;
    uint32_t flags2 = channelFull.flags2;

    TGChatReactionSettings *reactions = [[TGChatReactionSettings alloc] initWithTL:(TLChatReactions *)channelFull.available_reactions limit:channelFull.reactions_limit paidEnabled:(flags2 & 0x10000) != 0];

    TGStickerPackIdReference *emojiPack = nil;
    TLStickerSet *emojiset = (TLStickerSet *)channelFull.emojiset;
    if (emojiset != nil)
    {
        emojiPack = [[TGStickerPackIdReference alloc] initWithPackId:emojiset.n_id packAccessHash:emojiset.access_hash shortName:emojiset.short_name];
    }

    int64_t linkedPeerId = 0;
    if (channelFull.linked_chat_id != 0)
        linkedPeerId = TGPeerIdFromChannelId(channelFull.linked_chat_id);

    return [[TGConversationExtendedSettings alloc] initWithLinkedPeerId:linkedPeerId slowmodeSeconds:channelFull.slowmode_seconds slowmodeNextSendDate:channelFull.slowmode_next_send_date ttlPeriod:channelFull.ttl_period requestsPending:channelFull.requests_pending recentRequesters:channelFull.recent_requesters reactions:reactions antispam:(flags2 & 2) != 0 participantsHidden:(flags2 & 4) != 0 translationsDisabled:(flags2 & 8) != 0 viewForumAsMessages:(flags2 & 0x40) != 0 restrictedSponsored:(flags2 & 0x800) != 0 canViewStats:(flags & 0x100000) != 0 canViewParticipants:channelFull.canViewParticipants canDeleteChannel:(flags2 & 1) != 0 canSetUsername:channelFull.can_set_username statsDc:channelFull.stats_dc boostsApplied:channelFull.boosts_applied boostsUnrestrict:channelFull.boosts_unrestrict emojiPack:emojiPack];
}

+ (TGConversationExtendedSettings *)settingsWithChatFull:(TLChatFull *)chatFullValue
{
    id<TGConversationExtendedSettingsFull> chatFull = (id<TGConversationExtendedSettingsFull>)chatFullValue;
    uint32_t flags = chatFull.flags;
    TGChatReactionSettings *reactions = [[TGChatReactionSettings alloc] initWithTL:(TLChatReactions *)chatFull.available_reactions limit:chatFull.reactions_limit paidEnabled:false];

    return [[TGConversationExtendedSettings alloc] initWithLinkedPeerId:0 slowmodeSeconds:0 slowmodeNextSendDate:0 ttlPeriod:chatFull.ttl_period requestsPending:chatFull.requests_pending recentRequesters:chatFull.recent_requesters reactions:reactions antispam:false participantsHidden:false translationsDisabled:(flags & 0x80000) != 0 viewForumAsMessages:false restrictedSponsored:false canViewStats:false canViewParticipants:true canDeleteChannel:false canSetUsername:(flags & 0x80) != 0 statsDc:0 boostsApplied:0 boostsUnrestrict:0 emojiPack:nil];
}

- (instancetype)initWithLinkedPeerId:(int64_t)linkedPeerId slowmodeSeconds:(int32_t)slowmodeSeconds slowmodeNextSendDate:(int32_t)slowmodeNextSendDate ttlPeriod:(int32_t)ttlPeriod requestsPending:(int32_t)requestsPending recentRequesters:(NSArray *)recentRequesters reactions:(TGChatReactionSettings *)reactions antispam:(bool)antispam participantsHidden:(bool)participantsHidden translationsDisabled:(bool)translationsDisabled viewForumAsMessages:(bool)viewForumAsMessages restrictedSponsored:(bool)restrictedSponsored canViewStats:(bool)canViewStats canViewParticipants:(bool)canViewParticipants canDeleteChannel:(bool)canDeleteChannel canSetUsername:(bool)canSetUsername statsDc:(int32_t)statsDc boostsApplied:(int32_t)boostsApplied boostsUnrestrict:(int32_t)boostsUnrestrict emojiPack:(TGStickerPackIdReference *)emojiPack
{
    self = [super init];
    if (self != nil)
    {
        _linkedPeerId = linkedPeerId;
        _slowmodeSeconds = slowmodeSeconds;
        _slowmodeNextSendDate = slowmodeNextSendDate;
        _ttlPeriod = ttlPeriod;
        _requestsPending = requestsPending;
        _recentRequesters = recentRequesters;
        _reactions = reactions;
        _antispam = antispam;
        _participantsHidden = participantsHidden;
        _translationsDisabled = translationsDisabled;
        _viewForumAsMessages = viewForumAsMessages;
        _restrictedSponsored = restrictedSponsored;
        _canViewStats = canViewStats;
        _canViewParticipants = canViewParticipants;
        _canDeleteChannel = canDeleteChannel;
        _canSetUsername = canSetUsername;
        _statsDc = statsDc;
        _boostsApplied = boostsApplied;
        _boostsUnrestrict = boostsUnrestrict;
        _emojiPack = emojiPack;
    }
    return self;
}

- (instancetype)initWithKeyValueCoder:(PSKeyValueCoder *)coder
{
    int64_t linkedPeerId = [coder decodeInt64ForCKey:"lp"];
    int32_t slowmodeSeconds = [coder decodeInt32ForCKey:"sm"];
    int32_t slowmodeNextSendDate = [coder decodeInt32ForCKey:"smn"];
    int32_t ttlPeriod = [coder decodeInt32ForCKey:"ttl"];
    int32_t requestsPending = [coder decodeInt32ForCKey:"rp"];

    NSData *recentRequestersData = [coder decodeDataCorCKey:"rr"];
    NSMutableArray *recentRequesters = [[NSMutableArray alloc] init];
    const uint8_t *bytes = recentRequestersData.bytes;
    NSUInteger length = recentRequestersData.length;
    NSUInteger offset = 0;
    while (offset + 8 <= length)
    {
        int64_t value = 0;
        memcpy(&value, bytes + offset, 8);
        [recentRequesters addObject:@(value)];
        offset += 8;
    }

    TGChatReactionSettings *reactions = [coder decodeObjectForCKey:"re"];
    bool antispam = [coder decodeInt32ForCKey:"as"] != 0;
    bool participantsHidden = [coder decodeInt32ForCKey:"ph"] != 0;
    bool translationsDisabled = [coder decodeInt32ForCKey:"td"] != 0;
    bool viewForumAsMessages = [coder decodeInt32ForCKey:"vfm"] != 0;
    bool restrictedSponsored = [coder decodeInt32ForCKey:"rsp"] != 0;
    bool canViewStats = [coder decodeInt32ForCKey:"cvs"] != 0;
    bool canViewParticipants = [coder decodeInt32ForCKey:"cvp"] != 0;
    bool canDeleteChannel = [coder decodeInt32ForCKey:"cdc"] != 0;
    bool canSetUsername = [coder decodeInt32ForCKey:"csu"] != 0;
    int32_t statsDc = [coder decodeInt32ForCKey:"sdc"];
    int32_t boostsApplied = [coder decodeInt32ForCKey:"ba"];
    int32_t boostsUnrestrict = [coder decodeInt32ForCKey:"bu"];
    TGStickerPackIdReference *emojiPack = (TGStickerPackIdReference *)[coder decodeObjectForCKey:"ep"];

    return [self initWithLinkedPeerId:linkedPeerId slowmodeSeconds:slowmodeSeconds slowmodeNextSendDate:slowmodeNextSendDate ttlPeriod:ttlPeriod requestsPending:requestsPending recentRequesters:recentRequesters reactions:reactions antispam:antispam participantsHidden:participantsHidden translationsDisabled:translationsDisabled viewForumAsMessages:viewForumAsMessages restrictedSponsored:restrictedSponsored canViewStats:canViewStats canViewParticipants:canViewParticipants canDeleteChannel:canDeleteChannel canSetUsername:canSetUsername statsDc:statsDc boostsApplied:boostsApplied boostsUnrestrict:boostsUnrestrict emojiPack:emojiPack];
}

- (void)encodeWithKeyValueCoder:(PSKeyValueCoder *)coder
{
    [coder encodeInt64:_linkedPeerId forCKey:"lp"];
    [coder encodeInt32:_slowmodeSeconds forCKey:"sm"];
    [coder encodeInt32:_slowmodeNextSendDate forCKey:"smn"];
    [coder encodeInt32:_ttlPeriod forCKey:"ttl"];
    [coder encodeInt32:_requestsPending forCKey:"rp"];

    NSMutableData *recentRequestersData = [[NSMutableData alloc] init];
    for (NSNumber *requesterId in _recentRequesters)
    {
        int64_t value = requesterId.longLongValue;
        [recentRequestersData appendBytes:&value length:8];
    }
    [coder encodeData:recentRequestersData forCKey:"rr"];
    [coder encodeObject:_reactions forCKey:"re"];
    [coder encodeInt32:_antispam forCKey:"as"];
    [coder encodeInt32:_participantsHidden forCKey:"ph"];
    [coder encodeInt32:_translationsDisabled forCKey:"td"];
    [coder encodeInt32:_viewForumAsMessages forCKey:"vfm"];
    [coder encodeInt32:_restrictedSponsored forCKey:"rsp"];
    [coder encodeInt32:_canViewStats forCKey:"cvs"];
    [coder encodeInt32:_canViewParticipants forCKey:"cvp"];
    [coder encodeInt32:_canDeleteChannel forCKey:"cdc"];
    [coder encodeInt32:_canSetUsername forCKey:"csu"];
    [coder encodeInt32:_statsDc forCKey:"sdc"];
    [coder encodeInt32:_boostsApplied forCKey:"ba"];
    [coder encodeInt32:_boostsUnrestrict forCKey:"bu"];
    [coder encodeObject:_emojiPack forCKey:"ep"];
}

- (TGConversationExtendedSettings *)duplicate
{
    return [[TGConversationExtendedSettings alloc] initWithLinkedPeerId:_linkedPeerId slowmodeSeconds:_slowmodeSeconds slowmodeNextSendDate:_slowmodeNextSendDate ttlPeriod:_ttlPeriod requestsPending:_requestsPending recentRequesters:_recentRequesters reactions:_reactions antispam:_antispam participantsHidden:_participantsHidden translationsDisabled:_translationsDisabled viewForumAsMessages:_viewForumAsMessages restrictedSponsored:_restrictedSponsored canViewStats:_canViewStats canViewParticipants:_canViewParticipants canDeleteChannel:_canDeleteChannel canSetUsername:_canSetUsername statsDc:_statsDc boostsApplied:_boostsApplied boostsUnrestrict:_boostsUnrestrict emojiPack:_emojiPack];
}

- (TGConversationExtendedSettings *)withLinkedPeerId:(int64_t)linkedPeerId
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_linkedPeerId = linkedPeerId;
    return settings;
}

- (TGConversationExtendedSettings *)withSlowmodeSeconds:(int32_t)slowmodeSeconds
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_slowmodeSeconds = slowmodeSeconds;
    return settings;
}

- (TGConversationExtendedSettings *)withTtlPeriod:(int32_t)ttlPeriod
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_ttlPeriod = ttlPeriod;
    return settings;
}

- (TGConversationExtendedSettings *)withReactions:(TGChatReactionSettings *)reactions
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_reactions = reactions;
    return settings;
}

- (TGConversationExtendedSettings *)withAntispam:(bool)antispam
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_antispam = antispam;
    return settings;
}

- (TGConversationExtendedSettings *)withParticipantsHidden:(bool)participantsHidden
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_participantsHidden = participantsHidden;
    return settings;
}

- (TGConversationExtendedSettings *)withTranslationsDisabled:(bool)translationsDisabled
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_translationsDisabled = translationsDisabled;
    return settings;
}

- (TGConversationExtendedSettings *)withViewForumAsMessages:(bool)viewForumAsMessages
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_viewForumAsMessages = viewForumAsMessages;
    return settings;
}

- (TGConversationExtendedSettings *)withRestrictedSponsored:(bool)restrictedSponsored
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_restrictedSponsored = restrictedSponsored;
    return settings;
}

- (TGConversationExtendedSettings *)withBoostsUnrestrict:(int32_t)boostsUnrestrict
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_boostsUnrestrict = boostsUnrestrict;
    return settings;
}

- (TGConversationExtendedSettings *)withStatsDc:(int32_t)statsDc
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_statsDc = statsDc;
    return settings;
}

- (TGConversationExtendedSettings *)withEmojiPack:(TGStickerPackIdReference *)emojiPack
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_emojiPack = emojiPack;
    return settings;
}

- (TGConversationExtendedSettings *)withRequestsPending:(int32_t)requestsPending recentRequesters:(NSArray *)recentRequesters
{
    TGConversationExtendedSettings *settings = [self duplicate];
    settings->_requestsPending = requestsPending;
    settings->_recentRequesters = recentRequesters;
    return settings;
}

@end
