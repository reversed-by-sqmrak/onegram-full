#import "TGPeerSettingsSignals.h"

#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGStickerPackReference.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGCachedConversationData.h"
#import "TGChannelBannedRights+Telegraph.h"
#import "TGChatReactionSettings.h"
#import "TGConversation+Telegraph.h"
#import "TGConversationExtendedSettings.h"
#import "TGDatabase.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"
#import "TGTwoStepConfig.h"
#import "TGTwoStepConfigSignal.h"
#import "TGTwoStepUtils.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGUser.h"
#import "TGUserDataRequestBuilder.h"

#import "TLInputChannel.h"
#import "TLInputPeer.h"
#import "TLInputStickerSet.h"
#import "TLInputUser.h"
#import "TLEmojiStatus.h"
#import "TLmessages_AffectedHistory.h"
#import "TLmessages_Chats.h"
#import "TLChat.h"
#import "TLRPCmessages_sendMessage_manual.h"
#import "TLRPCmessages_setChatAvailableReactions.h"
#import "TLRPCmessages_setHistoryTTL.h"
#import "TLRPCmessages_toggleNoForwards.h"
#import "TLRPCmessages_editChatCreator.h"
#import "TLRPCmessages_editChatDefaultBannedRights.h"
#import "TLRPCchannels_toggleSlowMode.h"
#import "TLRPCchannels_getGroupsForDiscussion.h"
#import "TLRPCchannels_setDiscussionGroup.h"
#import "TLRPCchannels_toggleJoinToSend.h"
#import "TLRPCchannels_toggleJoinRequest.h"
#import "TLRPCchannels_toggleParticipantsHidden.h"
#import "TLRPCchannels_toggleAntiSpam.h"
#import "TLRPCchannels_toggleForum.h"
#import "TLRPCchannels_toggleViewForumAsMessages.h"
#import "TLRPCchannels_toggleSignatures.h"
#import "TLRPCchannels_toggleAutotranslation.h"
#import "TLRPCchannels_restrictSponsoredMessages.h"
#import "TLRPCchannels_setBoostsToUnblockRestrictions.h"
#import "TLRPCchannels_convertToGigagroup.h"
#import "TLRPCchannels_deleteParticipantHistory.h"
#import "TLRPCchannels_reportAntiSpamFalsePositive.h"
#import "TLRPCchannels_updateColor.h"
#import "TLRPCchannels_updateEmojiStatus.h"
#import "TLRPCchannels_setEmojiStickers.h"
#import "TLRPCchannels_toggleUsername.h"

@interface TGCachedConversationData (TGPeerSettingsExtendedSettings)
@property (nonatomic, strong, readonly) TGConversationExtendedSettings *extendedSettings;
- (TGCachedConversationData *)updateExtendedSettings:(TGConversationExtendedSettings *)extendedSettings;
@end

@implementation TGPeerSettingsSignals

+ (TLInputChannel *)inputChannel:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLInputChannel$inputChannel *channel = [[TLInputChannel$inputChannel alloc] init];
    TLInputPeer *peer = [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
    if ([peer isKindOfClass:[TLInputPeer$inputPeerChannel class]])
    {
        TLInputPeer$inputPeerChannel *channelPeer = (TLInputPeer$inputPeerChannel *)peer;
        channel.channel_id = channelPeer.channel_id;
        channel.access_hash = channelPeer.access_hash;
    }
    else
    {
        channel.channel_id = TGChannelIdFromPeerId(peerId);
        channel.access_hash = accessHash;
    }
    return channel;
}

+ (TLInputPeer *)inputPeer:(int64_t)peerId accessHash:(int64_t)accessHash
{
    return [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
}

+ (void)applyChats:(NSArray *)chats
{
    NSMutableArray *channels = [[NSMutableArray alloc] init];
    NSMutableDictionary *conversationDatas = [[NSMutableDictionary alloc] init];
    for (id chat in chats)
    {
        TGConversation *conversation = [[TGConversation alloc] initWithTelegraphChatDesc:chat];
        if (conversation.conversationId != 0)
        {
            if (TGPeerIdIsChannel(conversation.conversationId))
                [channels addObject:conversation];
            else
                conversationDatas[@(conversation.conversationId)] = conversation;
        }
    }
    if (channels.count != 0)
        [TGDatabaseInstance() updateChannels:channels];
    if (conversationDatas.count != 0)
        [TGDatabaseInstance() transactionAddMessages:nil updateConversationDatas:conversationDatas notifyAdded:true];
}

+ (void)applyUpdates:(id)updates
{
    if (updates == nil)
        return;
    [TGUserDataRequestBuilder executeUserDataUpdate:[updates users]];
    [self applyChats:[updates chats]];
    [[TGTelegramNetworking instance] addUpdates:updates];
}

+ (void)updateSettingsForPeerId:(int64_t)peerId block:(TGConversationExtendedSettings *(^)(TGConversationExtendedSettings *settings))block
{
    [TGDatabaseInstance() updateChannelCachedData:peerId block:^TGCachedConversationData *(TGCachedConversationData *data)
    {
        if (data.extendedSettings != nil)
        {
            TGConversationExtendedSettings *settings = block(data.extendedSettings);
            return [data updateExtendedSettings:settings];
        }
        return data;
    }];
}

+ (SSignal *)updatesSignal:(TLMetaRpc *)rpc applied:(void (^)(void))applied
{
    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(id updates)
    {
        [self applyUpdates:updates];
        if (applied != nil)
            applied();
        return [SSignal complete];
    }];
}

+ (SSignal *)updateSlowmodeSeconds:(int32_t)seconds peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleSlowMode$channels_toggleSlowMode *rpc = [[TLRPCchannels_toggleSlowMode$channels_toggleSlowMode alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.seconds = seconds;
    return [self updatesSignal:rpc applied:^
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withSlowmodeSeconds:seconds];
        }];
    }];
}

+ (SSignal *)updateReactions:(TGChatReactionSettings *)reactions peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_setChatAvailableReactions$messages_setChatAvailableReactions *rpc = [[TLRPCmessages_setChatAvailableReactions$messages_setChatAvailableReactions alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    rpc.available_reactions = [reactions tlReactions];
    int32_t flags = 0;
    if (reactions.limit >= 1)
    {
        rpc.reactions_limit = reactions.limit;
        flags |= 1;
    }
    bool isChannel = TGPeerIdIsChannel(peerId);
    if (!isChannel)
    {
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
        isChannel = conversation.isChannelGroup;
    }
    if (!isChannel)
    {
        rpc.paid_enabled = reactions.paidEnabled;
        flags |= 2;
    }
    rpc.flags = flags;

    return [self updatesSignal:rpc applied:^
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withReactions:reactions];
        }];
    }];
}

+ (SSignal *)availableReactionEmojis
{
    TLRPCmessages_fetchReactionCatalog_manual *rpc = [[TLRPCmessages_fetchReactionCatalog_manual alloc] init];
    rpc.hashValue = 0;
    return [[[TGTelegramNetworking instance] requestSignal:rpc] map:^id(TLReactionCatalog_manual *result)
    {
        if ([result isKindOfClass:[TLReactionCatalog_manual class]])
        {
            NSArray *activeEmojis = result.activeEmojis;
            if (activeEmojis != nil)
                return activeEmojis;
        }
        return @[];
    }];
}

+ (SSignal *)groupsForDiscussion
{
    TLRPCchannels_getGroupsForDiscussion$channels_getGroupsForDiscussion *rpc = [[TLRPCchannels_getGroupsForDiscussion$channels_getGroupsForDiscussion alloc] init];
    return [[[TGTelegramNetworking instance] requestSignal:rpc] map:^id(TLmessages_Chats *result)
    {
        NSMutableArray *conversations = [[NSMutableArray alloc] init];
        for (id chat in result.chats)
        {
            TGConversation *conversation = [[TGConversation alloc] initWithTelegraphChatDesc:chat];
            if (conversation.conversationId != 0)
                [conversations addObject:conversation];
        }
        [TGPeerSettingsSignals applyChats:result.chats];
        return conversations;
    }];
}

+ (SSignal *)setDiscussionGroupPeerId:(int64_t)groupPeerId groupAccessHash:(int64_t)groupAccessHash forChannelPeerId:(int64_t)channelPeerId channelAccessHash:(int64_t)channelAccessHash previousGroupPeerId:(int64_t)previousGroupPeerId
{
    TLRPCchannels_setDiscussionGroup$channels_setDiscussionGroup *rpc = [[TLRPCchannels_setDiscussionGroup$channels_setDiscussionGroup alloc] init];
    rpc.broadcast = [self inputChannel:channelPeerId accessHash:channelAccessHash];
    if (groupPeerId != 0)
        rpc.group = [self inputChannel:groupPeerId accessHash:groupAccessHash];
    else
        rpc.group = [[TLInputChannel$inputChannelEmpty alloc] init];

    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(id result)
    {
        if (![result boolValue])
            return [SSignal fail:nil];
        if (previousGroupPeerId != 0 && previousGroupPeerId != groupPeerId)
        {
            [TGPeerSettingsSignals updateSettingsForPeerId:previousGroupPeerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
            {
                return [settings withLinkedPeerId:0];
            }];
        }
        [TGPeerSettingsSignals updateSettingsForPeerId:channelPeerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withLinkedPeerId:groupPeerId];
        }];
        if (groupPeerId != 0)
        {
            [TGPeerSettingsSignals updateSettingsForPeerId:groupPeerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
            {
                return [settings withLinkedPeerId:channelPeerId];
            }];
        }
        return [SSignal complete];
    }];
}

+ (SSignal *)updateHistoryTtl:(int32_t)ttl peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_setHistoryTTL$messages_setHistoryTTL *rpc = [[TLRPCmessages_setHistoryTTL$messages_setHistoryTTL alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    rpc.period = ttl;
    return [self updatesSignal:rpc applied:^
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withTtlPeriod:ttl];
        }];
    }];
}

+ (SSignal *)toggleNoForwards:(bool)noForwards peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_toggleNoForwards$messages_toggleNoForwards *rpc = [[TLRPCmessages_toggleNoForwards$messages_toggleNoForwards alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    rpc.enabled = noForwards;
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)toggleJoinToSend:(bool)joinToSend peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleJoinToSend$channels_toggleJoinToSend *rpc = [[TLRPCchannels_toggleJoinToSend$channels_toggleJoinToSend alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.enabled = joinToSend;
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)toggleJoinRequest:(bool)joinRequest peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleJoinRequest$channels_toggleJoinRequest *rpc = [[TLRPCchannels_toggleJoinRequest$channels_toggleJoinRequest alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.enabled = joinRequest;
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)toggleParticipantsHidden:(bool)participantsHidden peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleParticipantsHidden$channels_toggleParticipantsHidden *rpc = [[TLRPCchannels_toggleParticipantsHidden$channels_toggleParticipantsHidden alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.enabled = participantsHidden;
    return [self updatesSignal:rpc applied:^
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withParticipantsHidden:participantsHidden];
        }];
    }];
}

+ (SSignal *)toggleAntispam:(bool)antispam peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleAntiSpam$channels_toggleAntiSpam *rpc = [[TLRPCchannels_toggleAntiSpam$channels_toggleAntiSpam alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.enabled = antispam;
    return [self updatesSignal:rpc applied:^
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withAntispam:antispam];
        }];
    }];
}

+ (SSignal *)toggleForum:(bool)forum tabs:(bool)tabs peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleForum$channels_toggleForum *rpc = [[TLRPCchannels_toggleForum$channels_toggleForum alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.enabled = forum;
    rpc.tabs = tabs;
    rpc.sidebar = false;
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)toggleViewForumAsMessages:(bool)viewForumAsMessages peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleViewForumAsMessages$channels_toggleViewForumAsMessages *rpc = [[TLRPCchannels_toggleViewForumAsMessages$channels_toggleViewForumAsMessages alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.enabled = viewForumAsMessages;
    return [self updatesSignal:rpc applied:^
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withViewForumAsMessages:viewForumAsMessages];
        }];
    }];
}

+ (SSignal *)toggleSignatures:(bool)signatures profiles:(bool)profiles peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleSignatures$channels_toggleSignatures *rpc = [[TLRPCchannels_toggleSignatures$channels_toggleSignatures alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    int32_t flags = signatures ? 1 : 0;
    if (profiles)
        flags |= 2;
    rpc.flags = flags;
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)toggleAutotranslation:(bool)autotranslation peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleAutotranslation$channels_toggleAutotranslation *rpc = [[TLRPCchannels_toggleAutotranslation$channels_toggleAutotranslation alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.enabled = autotranslation;
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)toggleRestrictSponsored:(bool)restrictSponsored peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_restrictSponsoredMessages$channels_restrictSponsoredMessages *rpc = [[TLRPCchannels_restrictSponsoredMessages$channels_restrictSponsoredMessages alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.restricted = restrictSponsored;
    return [self updatesSignal:rpc applied:^
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withRestrictedSponsored:restrictSponsored];
        }];
    }];
}

+ (SSignal *)updateBoostsToUnblockRestrictions:(int32_t)boosts peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_setBoostsToUnblockRestrictions$channels_setBoostsToUnblockRestrictions *rpc = [[TLRPCchannels_setBoostsToUnblockRestrictions$channels_setBoostsToUnblockRestrictions alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.boosts = boosts;
    return [self updatesSignal:rpc applied:^
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withBoostsUnrestrict:boosts];
        }];
    }];
}

+ (SSignal *)convertToGigagroupPeerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_convertToGigagroup$channels_convertToGigagroup *rpc = [[TLRPCchannels_convertToGigagroup$channels_convertToGigagroup alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)deleteParticipantHistoryUserId:(int64_t)userId peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_deleteParticipantHistory$channels_deleteParticipantHistory *rpc = [[TLRPCchannels_deleteParticipantHistory$channels_deleteParticipantHistory alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    TGUser *user = [TGDatabaseInstance() loadUser:userId];
    rpc.participant = [TGTelegraphInstance createInputPeerForConversation:userId accessHash:user.phoneNumberHash];
    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(TLmessages_AffectedHistory *affectedHistory)
    {
        if (affectedHistory.offset < 1)
            return [SSignal complete];
        return [TGPeerSettingsSignals deleteParticipantHistoryUserId:userId peerId:peerId accessHash:accessHash];
    }];
}

+ (SSignal *)reportAntispamFalsePositiveMessageId:(int32_t)messageId peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_reportAntiSpamFalsePositive$channels_reportAntiSpamFalsePositive *rpc = [[TLRPCchannels_reportAntiSpamFalsePositive$channels_reportAntiSpamFalsePositive alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.msg_id = messageId;
    return [[TGTelegramNetworking instance] requestSignal:rpc];
}

+ (SSignal *)transferOwnershipPeerId:(int64_t)peerId accessHash:(int64_t)accessHash userId:(int64_t)userId password:(NSString *)password
{
    return [[[TGTwoStepConfigSignal twoStepConfig] take:1] mapToSignal:^SSignal *(TGTwoStepConfig *config)
    {
        if (!config.hasPassword)
            return [SSignal fail:@"PASSWORD_MISSING"];
        TLRPCmessages_editChatCreator$messages_editChatCreator *rpc = [[TLRPCmessages_editChatCreator$messages_editChatCreator alloc] init];
        rpc.peer = [TGPeerSettingsSignals inputPeer:peerId accessHash:accessHash];
        rpc.user_id = [TGTelegraphInstance createInputUserForUid:userId];
        rpc.password = [TGTwoStepUtils srpPasswordWithPassword:password algo:config.currentAlgo srpId:config.srpId srpB:config.srpB];
        return [[[[TGTelegramNetworking instance] requestSignal:rpc] catch:^SSignal *(id error)
        {
            NSString *errorText = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
            return [SSignal fail:errorText];
        }] mapToSignal:^SSignal *(id updates)
        {
            [TGPeerSettingsSignals applyUpdates:updates];
            return [SSignal complete];
        }];
    }];
}

+ (SSignal *)updateDefaultBannedRights:(TGChannelBannedRights *)rights peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_editChatDefaultBannedRights$messages_editChatDefaultBannedRights *rpc = [[TLRPCmessages_editChatDefaultBannedRights$messages_editChatDefaultBannedRights alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    TGChannelBannedRights *zeroTimeoutRights = [[TGChannelBannedRights alloc] initWithFlags:[rights tlFlags] timeout:0];
    rpc.banned_rights = [zeroTimeoutRights tlRights];
    return [[[[TGTelegramNetworking instance] requestSignal:rpc] catch:^SSignal *(id error)
    {
        NSString *errorText = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
        if ([errorText isEqualToString:@"CHAT_NOT_MODIFIED"])
            return [SSignal single:nil];
        return [SSignal fail:error];
    }] mapToSignal:^SSignal *(id updates)
    {
        [TGPeerSettingsSignals applyUpdates:updates];
        return [SSignal complete];
    }];
}

+ (SSignal *)updateColorId:(int32_t)colorId backgroundEmojiId:(int64_t)backgroundEmojiId forProfile:(bool)forProfile peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_updateColor$channels_updateColor *rpc = [[TLRPCchannels_updateColor$channels_updateColor alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    int32_t flags = forProfile ? 2 : 0;
    if (colorId >= 0)
    {
        rpc.color = colorId;
        flags |= 4;
    }
    if (backgroundEmojiId != 0)
    {
        rpc.background_emoji_id = backgroundEmojiId;
        flags |= 1;
    }
    rpc.flags = flags;
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)updateEmojiStatusDocumentId:(int64_t)documentId until:(int32_t)until peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_updateEmojiStatus$channels_updateEmojiStatus *rpc = [[TLRPCchannels_updateEmojiStatus$channels_updateEmojiStatus alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    TLEmojiStatus *emojiStatus = nil;
    if (documentId != 0)
    {
        TLEmojiStatus$emojiStatus *status = [[TLEmojiStatus$emojiStatus alloc] init];
        status.document_id = documentId;
        if (until >= 1)
        {
            status.flags = 1;
            status.until = until;
        }
        emojiStatus = status;
    }
    else
    {
        emojiStatus = [[TLEmojiStatus$emojiStatusEmpty alloc] init];
    }
    rpc.emoji_status = emojiStatus;
    return [self updatesSignal:rpc applied:nil];
}

+ (SSignal *)setEmojiPack:(TGStickerPackIdReference *)emojiPack peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_setEmojiStickers$channels_setEmojiStickers *rpc = [[TLRPCchannels_setEmojiStickers$channels_setEmojiStickers alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    if (emojiPack != nil)
    {
        TLInputStickerSet$inputStickerSetID *stickerset = [[TLInputStickerSet$inputStickerSetID alloc] init];
        stickerset.n_id = emojiPack.packId;
        stickerset.access_hash = emojiPack.packAccessHash;
        rpc.stickerset = stickerset;
    }
    else
    {
        rpc.stickerset = [[TLInputStickerSet$inputStickerSetEmpty alloc] init];
    }
    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(id result)
    {
        [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
        {
            return [settings withEmojiPack:emojiPack];
        }];
        return [SSignal complete];
    }];
}

+ (SSignal *)toggleUsername:(NSString *)username active:(bool)active peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCchannels_toggleUsername$channels_toggleUsername *rpc = [[TLRPCchannels_toggleUsername$channels_toggleUsername alloc] init];
    rpc.channel = [self inputChannel:peerId accessHash:accessHash];
    rpc.username = username;
    rpc.active = active;
    return [[TGTelegramNetworking instance] requestSignal:rpc];
}

@end
