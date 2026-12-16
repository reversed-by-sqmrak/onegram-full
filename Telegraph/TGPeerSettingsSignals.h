#import <Foundation/Foundation.h>

@class SSignal;
@class TLMetaRpc;
@class TLInputChannel;
@class TLInputPeer;
@class TGConversationExtendedSettings;
@class TGChatReactionSettings;
@class TGChannelBannedRights;
@class TGStickerPackIdReference;

@interface TGPeerSettingsSignals : NSObject

+ (TLInputChannel *)inputChannel:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (TLInputPeer *)inputPeer:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (void)applyChats:(NSArray *)chats;
+ (void)applyUpdates:(id)updates;
+ (void)updateSettingsForPeerId:(int64_t)peerId block:(TGConversationExtendedSettings *(^)(TGConversationExtendedSettings *settings))block;
+ (SSignal *)updatesSignal:(TLMetaRpc *)rpc applied:(void (^)(void))applied;

+ (SSignal *)updateSlowmodeSeconds:(int32_t)seconds peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)updateReactions:(TGChatReactionSettings *)reactions peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)availableReactionEmojis;
+ (SSignal *)groupsForDiscussion;
+ (SSignal *)setDiscussionGroupPeerId:(int64_t)groupPeerId groupAccessHash:(int64_t)groupAccessHash forChannelPeerId:(int64_t)channelPeerId channelAccessHash:(int64_t)channelAccessHash previousGroupPeerId:(int64_t)previousGroupPeerId;
+ (SSignal *)updateHistoryTtl:(int32_t)ttl peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleNoForwards:(bool)noForwards peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleJoinToSend:(bool)joinToSend peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleJoinRequest:(bool)joinRequest peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleParticipantsHidden:(bool)participantsHidden peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleAntispam:(bool)antispam peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleForum:(bool)forum tabs:(bool)tabs peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleViewForumAsMessages:(bool)viewForumAsMessages peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleSignatures:(bool)signatures profiles:(bool)profiles peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleAutotranslation:(bool)autotranslation peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleRestrictSponsored:(bool)restrictSponsored peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)updateBoostsToUnblockRestrictions:(int32_t)boosts peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)convertToGigagroupPeerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)deleteParticipantHistoryUserId:(int64_t)userId peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)reportAntispamFalsePositiveMessageId:(int32_t)messageId peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)transferOwnershipPeerId:(int64_t)peerId accessHash:(int64_t)accessHash userId:(int64_t)userId password:(NSString *)password;
+ (SSignal *)updateDefaultBannedRights:(TGChannelBannedRights *)rights peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)updateColorId:(int32_t)colorId backgroundEmojiId:(int64_t)backgroundEmojiId forProfile:(bool)forProfile peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)updateEmojiStatusDocumentId:(int64_t)documentId until:(int32_t)until peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)setEmojiPack:(TGStickerPackIdReference *)emojiPack peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)toggleUsername:(NSString *)username active:(bool)active peerId:(int64_t)peerId accessHash:(int64_t)accessHash;

@end
