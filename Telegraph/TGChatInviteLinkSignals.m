#import "TGChatInviteLinkSignals.h"

#import "../submodules/LegacyComponents/LegacyComponents/ActionStage.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGCachedConversationData.h"
#import "TGConversationExtendedSettings.h"
#import "TGChatInviteAdmin.h"
#import "TGChatInviteImporter.h"
#import "TGChatInviteImporterList.h"
#import "TGChatInviteLink.h"
#import "TGChatInviteLinkList.h"
#import "TGChatInviteLinkRevocation.h"
#import "TGConversation+Telegraph.h"
#import "TGDatabase.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"
#import "TGUserDataRequestBuilder.h"

#import "TLInputPeer.h"
#import "TLInputUser.h"
#import "TLExportedChatInvite.h"
#import "TLmessages_ExportedChatInvite.h"
#import "TLmessages_ExportedChatInvites.h"
#import "TLmessages_ChatInviteImporters.h"
#import "TLmessages_ChatAdminsWithInvites.h"
#import "TLChatInviteImporter.h"
#import "TLChatAdminWithInvites.h"
#import "TLRPCmessages_getExportedChatInvites.h"
#import "TLRPCmessages_getExportedChatInvite.h"
#import "TLRPCmessages_exportChatInvite.h"
#import "TLRPCmessages_editExportedChatInvite.h"
#import "TLRPCmessages_deleteExportedChatInvite.h"
#import "TLRPCmessages_deleteRevokedExportedChatInvites.h"
#import "TLRPCmessages_getAdminsWithInvites.h"
#import "TLRPCmessages_getChatInviteImporters.h"
#import "TLRPCmessages_hideChatJoinRequest.h"
#import "TLRPCmessages_hideAllChatJoinRequests.h"

@interface TGCachedConversationData (TGChatInviteLinkExtendedSettings)
@property (nonatomic, strong, readonly) TGConversationExtendedSettings *extendedSettings;
- (TGCachedConversationData *)updateExtendedSettings:(TGConversationExtendedSettings *)extendedSettings;
@end

@implementation TGChatInviteLinkSignals

+ (TLInputPeer *)inputPeer:(int64_t)peerId accessHash:(int64_t)accessHash
{
    return [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
}

+ (void)storePrimaryLink:(NSString *)link peerId:(int64_t)peerId
{
    if (link.length == 0)
        return;

    if (TGPeerIdIsChannel(peerId))
    {
        [TGDatabaseInstance() updateChannelCachedData:peerId block:^TGCachedConversationData *(TGCachedConversationData *data)
        {
            if (data == nil)
                data = [[TGCachedConversationData alloc] init];
            return [data updatePrivateLink:link];
        }];
    }
    else
    {
        [ActionStageInstance() dispatchOnStageQueue:^
        {
            TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
            if (conversation != nil && conversation.chatParticipants != nil)
            {
                TGConversation *updatedConversation = [conversation copy];
                TGConversationParticipantsData *participants = [conversation.chatParticipants copy];
                [updatedConversation setChatParticipants:participants];
                [participants setExportedChatInviteString:link];
                [TGDatabaseInstance() storeConversationParticipantData:peerId participantData:participants];
                [TGDatabaseInstance() transactionAddMessages:nil updateConversationDatas:@{@(updatedConversation.conversationId): updatedConversation} notifyAdded:true];
            }
        }];
    }
}

+ (void)storeRequestsPending:(int32_t)requestsPending recentRequesters:(NSArray *)recentRequesters peerId:(int64_t)peerId
{
    [TGDatabaseInstance() updateChannelCachedData:peerId block:^TGCachedConversationData *(TGCachedConversationData *data)
    {
        if (data.extendedSettings != nil)
            return [data updateExtendedSettings:[data.extendedSettings withRequestsPending:requestsPending recentRequesters:recentRequesters]];
        return data;
    }];
}

+ (SSignal *)inviteLinksForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash adminId:(int64_t)adminId revoked:(bool)revoked offset:(TGChatInviteLink *)offset limit:(int32_t)limit
{
    TLRPCmessages_getExportedChatInvites$messages_getExportedChatInvites *rpc = [[TLRPCmessages_getExportedChatInvites$messages_getExportedChatInvites alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    if (adminId == 0)
        adminId = TGTelegraphInstance.clientUserId;
    rpc.admin_id = [TGTelegraphInstance createInputUserForUid:adminId];
    int32_t flags = revoked ? 8 : 0;
    if (offset != nil)
    {
        rpc.offset_date = offset.date;
        rpc.offset_link = offset.link;
        flags |= 4;
    }
    rpc.flags = flags;
    rpc.limit = limit;

    return [[[TGTelegramNetworking instance] requestSignal:rpc] map:^id(TLmessages_ExportedChatInvites *result)
    {
        [TGUserDataRequestBuilder executeUserDataUpdate:result.users];
        NSMutableArray *links = [[NSMutableArray alloc] init];
        for (TLExportedChatInvite *invite in result.invites)
        {
            TGChatInviteLink *link = [[TGChatInviteLink alloc] initWithTL:invite];
            if (link != nil)
                [links addObject:link];
        }
        return [[TGChatInviteLinkList alloc] initWithCount:result.count links:links];
    }];
}

+ (TGChatInviteLink *)linkFromResult:(TLmessages_ExportedChatInvite *)result
{
    TLmessages_ExportedChatInvite$messages_exportedChatInvite *exported = nil;
    if ([result isKindOfClass:[TLmessages_ExportedChatInvite$messages_exportedChatInvite class]])
        exported = (TLmessages_ExportedChatInvite$messages_exportedChatInvite *)result;
    else if ([result isKindOfClass:[TLmessages_ExportedChatInvite$messages_exportedChatInviteReplaced class]])
        exported = (TLmessages_ExportedChatInvite$messages_exportedChatInvite *)result;
    if (exported != nil)
    {
        [TGUserDataRequestBuilder executeUserDataUpdate:exported.users];
        return [[TGChatInviteLink alloc] initWithTL:exported.invite];
    }
    return nil;
}

+ (SSignal *)inviteLinkForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash link:(NSString *)link
{
    TLRPCmessages_getExportedChatInvite$messages_getExportedChatInvite *rpc = [[TLRPCmessages_getExportedChatInvite$messages_getExportedChatInvite alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    rpc.link = link;

    return [[[TGTelegramNetworking instance] requestSignal:rpc] map:^id(TLmessages_ExportedChatInvite *result)
    {
        return [TGChatInviteLinkSignals linkFromResult:result];
    }];
}

+ (SSignal *)createInviteLinkForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash title:(NSString *)title expireDate:(int32_t)expireDate usageLimit:(int32_t)usageLimit requestNeeded:(bool)requestNeeded
{
    TLRPCmessages_exportChatInvite$messages_exportChatInvite *rpc = [[TLRPCmessages_exportChatInvite$messages_exportChatInvite alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    int32_t flags = 0;
    if (expireDate != 0)
    {
        rpc.expire_date = expireDate;
        flags |= 1;
    }
    if (usageLimit != 0 && !requestNeeded)
    {
        rpc.usage_limit = usageLimit;
        flags |= 2;
    }
    if (requestNeeded)
        flags |= 8;
    if (title.length != 0)
    {
        rpc.title = title;
        flags |= 0x10;
    }
    rpc.flags = flags;

    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(TLmessages_ExportedChatInvite *result)
    {
        TGChatInviteLink *link = [TGChatInviteLinkSignals linkFromResult:result];
        if (link != nil)
            return [SSignal single:link];
        return [SSignal fail:nil];
    }];
}

+ (SSignal *)editInviteLinkForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash link:(NSString *)link title:(NSString *)title expireDate:(int32_t)expireDate usageLimit:(int32_t)usageLimit requestNeeded:(bool)requestNeeded
{
    TLRPCmessages_editExportedChatInvite$messages_editExportedChatInvite *rpc = [[TLRPCmessages_editExportedChatInvite$messages_editExportedChatInvite alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    rpc.link = link;
    rpc.flags = 27;
    rpc.expire_date = expireDate;
    if (requestNeeded)
        usageLimit = 0;
    rpc.usage_limit = usageLimit;
    rpc.request_needed = requestNeeded;
    rpc.title = title ?: @"";
    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(TLmessages_ExportedChatInvite *result)
    {
        TGChatInviteLink *link = [TGChatInviteLinkSignals linkFromResult:result];
        if (link != nil)
            return [SSignal single:link];
        return [SSignal fail:nil];
    }];
}

+ (SSignal *)revokeInviteLinkForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash link:(NSString *)link
{
    TLRPCmessages_editExportedChatInvite$messages_editExportedChatInvite *rpc = [[TLRPCmessages_editExportedChatInvite$messages_editExportedChatInvite alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    rpc.link = link;
    rpc.flags = 4;

    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(TLmessages_ExportedChatInvite *result)
    {
        TGChatInviteLink *revokedLink = [TGChatInviteLinkSignals linkFromResult:result];
        TGChatInviteLink *replacementLink = nil;
        if ([result isKindOfClass:[TLmessages_ExportedChatInvite$messages_exportedChatInviteReplaced class]])
        {
            replacementLink = [[TGChatInviteLink alloc] initWithTL:((TLmessages_ExportedChatInvite$messages_exportedChatInviteReplaced *)result).n_new_invite];
            if (replacementLink.permanent)
                [TGChatInviteLinkSignals storePrimaryLink:replacementLink.link peerId:peerId];
        }
        if (revokedLink != nil)
            return [SSignal single:[[TGChatInviteLinkRevocation alloc] initWithRevokedLink:revokedLink replacementLink:replacementLink]];
        return [SSignal fail:nil];
    }];
}

+ (SSignal *)deleteInviteLinkForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash link:(NSString *)link
{
    TLRPCmessages_deleteExportedChatInvite$messages_deleteExportedChatInvite *rpc = [[TLRPCmessages_deleteExportedChatInvite$messages_deleteExportedChatInvite alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    rpc.link = link;
    return [[TGTelegramNetworking instance] requestSignal:rpc];
}

+ (SSignal *)deleteRevokedInviteLinksForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash adminId:(int64_t)adminId
{
    TLRPCmessages_deleteRevokedExportedChatInvites$messages_deleteRevokedExportedChatInvites *rpc = [[TLRPCmessages_deleteRevokedExportedChatInvites$messages_deleteRevokedExportedChatInvites alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    if (adminId == 0)
        adminId = TGTelegraphInstance.clientUserId;
    rpc.admin_id = [TGTelegraphInstance createInputUserForUid:adminId];
    return [[TGTelegramNetworking instance] requestSignal:rpc];
}

+ (SSignal *)invitingAdminsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_getAdminsWithInvites$messages_getAdminsWithInvites *rpc = [[TLRPCmessages_getAdminsWithInvites$messages_getAdminsWithInvites alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];

    return [[[TGTelegramNetworking instance] requestSignal:rpc] map:^id(TLmessages_ChatAdminsWithInvites *result)
    {
        [TGUserDataRequestBuilder executeUserDataUpdate:result.users];
        NSMutableArray *admins = [[NSMutableArray alloc] init];
        for (TLChatAdminWithInvites *admin in result.admins)
        {
            [admins addObject:[[TGChatInviteAdmin alloc] initWithAdminId:admin.admin_id invitesCount:admin.invites_count revokedInvitesCount:admin.revoked_invites_count]];
        }
        return admins;
    }];
}

+ (SSignal *)importersForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash link:(NSString *)link requested:(bool)requested query:(NSString *)query offset:(TGChatInviteImporter *)offset limit:(int32_t)limit
{
    TLRPCmessages_getChatInviteImporters$messages_getChatInviteImporters *rpc = [[TLRPCmessages_getChatInviteImporters$messages_getChatInviteImporters alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    int32_t flags = requested ? 1 : 0;
    if (link.length != 0)
    {
        rpc.link = link;
        flags |= 2;
    }
    if (query.length != 0)
    {
        rpc.q = query;
        flags |= 4;
    }
    rpc.flags = flags;
    if (offset != nil)
    {
        rpc.offset_date = offset.date;
        rpc.offset_user = [TGTelegraphInstance createInputUserForUid:offset.userId];
    }
    else
    {
        rpc.offset_user = [[TLInputUser$inputUserEmpty alloc] init];
    }
    rpc.limit = limit;

    return [[[TGTelegramNetworking instance] requestSignal:rpc] map:^id(TLmessages_ChatInviteImporters *result)
    {
        [TGUserDataRequestBuilder executeUserDataUpdate:result.users];
        NSMutableArray *importers = [[NSMutableArray alloc] init];
        for (TLChatInviteImporter *importer in result.importers)
        {
            [importers addObject:[[TGChatInviteImporter alloc] initWithTL:importer]];
        }
        return [[TGChatInviteImporterList alloc] initWithCount:result.count importers:importers];
    }];
}

+ (SSignal *)processJoinRequestForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash userId:(int64_t)userId approve:(bool)approve
{
    TLRPCmessages_hideChatJoinRequest$messages_hideChatJoinRequest *rpc = [[TLRPCmessages_hideChatJoinRequest$messages_hideChatJoinRequest alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    rpc.user_id = [TGTelegraphInstance createInputUserForUid:userId];
    rpc.flags = approve ? 1 : 0;

    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(id updates)
    {
        [[TGTelegramNetworking instance] addUpdates:updates];
        return [SSignal complete];
    }];
}

+ (SSignal *)processAllJoinRequestsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash link:(NSString *)link approve:(bool)approve
{
    TLRPCmessages_hideAllChatJoinRequests$messages_hideAllChatJoinRequests *rpc = [[TLRPCmessages_hideAllChatJoinRequests$messages_hideAllChatJoinRequests alloc] init];
    rpc.peer = [self inputPeer:peerId accessHash:accessHash];
    int32_t flags = approve ? 1 : 0;
    if (link.length != 0)
    {
        rpc.link = link;
        flags |= 2;
    }
    rpc.flags = flags;

    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(id updates)
    {
        [[TGTelegramNetworking instance] addUpdates:updates];
        if (link.length == 0)
            [TGChatInviteLinkSignals storeRequestsPending:0 recentRequesters:@[] peerId:peerId];
        return [SSignal complete];
    }];
}

@end
