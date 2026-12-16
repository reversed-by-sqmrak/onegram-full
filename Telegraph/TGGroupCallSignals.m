#import "TGGroupCallSignals.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TL/TLMetaScheme.h"
#import "TGTelegramNetworking.h"
#import "TGTelegraph.h"
#import "TGDatabase.h"
#import "TGUserDataRequestBuilder.h"
#import "TGConversation+Telegraph.h"

#import "TGGroupCallInfo.h"
#import "TGGroupCallParticipantsPage.h"
#import "TGGroupCallParticipant.h"
#import "TGGroupCallJoinResult.h"
#import "TGGroupCallReference.h"
#import "TGGroupCallStreamPart.h"
#import "TGGroupCallFullInfo.h"

static int64_t TGGroupCallSignalsPeerIdForPeer(TLPeer *peer)
{
    if ([peer isKindOfClass:[TLPeer$peerUser class]])
        return TGPeerIdFromUserId(((TLPeer$peerUser *)peer).user_id);
    if ([peer isKindOfClass:[TLPeer$peerChat class]])
        return TGPeerIdFromGroupId(((TLPeer$peerChat *)peer).chat_id);
    if ([peer isKindOfClass:[TLPeer$peerChannel class]])
        return TGPeerIdFromChannelId(((TLPeer$peerChannel *)peer).channel_id);
    return 0;
}

@implementation TGGroupCallSignals

+ (TLInputPeer *)inputPeerForPeerId:(int64_t)peerId
{
    if (peerId == 0 || peerId == [TGTelegraphInstance clientUserId])
        return [[TLInputPeer$inputPeerSelf alloc] init];

    int64_t accessHash = 0;
    if (TGPeerIdIsUser(peerId))
    {
        TGUser *user = [TGDatabaseInstance() loadUser:peerId];
        accessHash = user.phoneNumberHash;
    }
    else
    {
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
        accessHash = conversation.accessHash;
    }
    return [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
}

+ (void)processUsers:(NSArray *)users chats:(NSArray *)chats
{
    NSMutableArray *userList = [[NSMutableArray alloc] init];
    for (id user in users)
    {
        if ([user isKindOfClass:[TLUser class]])
            [userList addObject:user];
    }
    if (userList.count != 0)
        [TGUserDataRequestBuilder executeUserDataUpdate:userList];

    NSMutableArray *channelConversations = [[NSMutableArray alloc] init];
    for (id chat in chats)
    {
        if ([chat isKindOfClass:[TLChat class]])
        {
            TGConversation *conversation = [[TGConversation alloc] initWithTelegraphChatDesc:chat];
            if (conversation != nil && TGPeerIdIsChannel(conversation.conversationId))
                [channelConversations addObject:conversation];
        }
    }
    if (channelConversations.count != 0)
        [TGDatabaseInstance() updateChannels:channelConversations];
}

+ (NSArray *)updatesFromUpdates:(id)updates
{
    if ([updates isKindOfClass:[TLUpdates$updates class]] || [updates isKindOfClass:[TLUpdates$updatesCombined class]])
    {
        NSArray *updatesList = (NSArray *)[updates updates];
        return updatesList != nil ? updatesList : @[];
    }
    if ([updates isKindOfClass:[TLUpdates$updateShort class]])
    {
        TLUpdates$updateShort *shortUpdate = (TLUpdates$updateShort *)updates;
        TLUpdate *update = shortUpdate.update;
        return update != nil ? @[update] : @[];
    }
    return @[];
}

+ (SSignal *)updatesRequest:(id)request
{
    return [[[TGTelegramNetworking instance] requestSignal:request] onNext:^(id next)
    {
        if ([next isKindOfClass:[TLUpdates class]])
            [[TGTelegramNetworking instance] addUpdates:next];
    }];
}

+ (TGGroupCallParticipantsPage *)pageWithParticipants:(NSArray *)participants nextOffset:(NSString *)nextOffset totalCount:(int32_t)totalCount version:(int32_t)version
{
    NSMutableArray *convertedParticipants = [[NSMutableArray alloc] init];
    for (id participant in participants)
    {
        if ([participant isKindOfClass:[TLGroupCallParticipant class]])
        {
            TGGroupCallParticipant *converted = [TGGroupCallParticipant participantWithGroupCallParticipant:participant];
            if (converted != nil)
                [convertedParticipants addObject:converted];
        }
    }
    return [[TGGroupCallParticipantsPage alloc] initWithParticipants:convertedParticipants nextOffset:nextOffset totalCount:totalCount version:version];
}

+ (SSignal *)createGroupCallForPeerId:(int64_t)peerId title:(NSString *)title scheduleDate:(int32_t)scheduleDate
{
    TLRPCphone_createGroupCall$phone_createGroupCall *request = [[TLRPCphone_createGroupCall$phone_createGroupCall alloc] init];
    int32_t flags = title.length != 0 ? 1 : 0;
    if (scheduleDate != 0)
        flags |= 2;
    request.flags = flags;
    request.peer = [self inputPeerForPeerId:peerId];
    request.random_id = arc4random();
    request.title = title;
    request.schedule_date = scheduleDate;

    return [[self updatesRequest:request] mapToSignal:^SSignal *(id next)
    {
        for (TLUpdate *update in [TGGroupCallSignals updatesFromUpdates:next])
        {
            if ([update isKindOfClass:[TLUpdate$updateGroupCall class]])
            {
                TLUpdate$updateGroupCall *groupCallUpdate = (TLUpdate$updateGroupCall *)update;
                TGGroupCallInfo *info = [TGGroupCallInfo infoWithGroupCall:groupCallUpdate.call];
                if (info != nil)
                    return [SSignal single:info];
            }
        }
        return [SSignal fail:nil];
    }];
}

+ (SSignal *)groupCallWithReference:(TGGroupCallReference *)reference limit:(int32_t)limit
{
    TLRPCphone_getGroupCall$phone_getGroupCall *request = [[TLRPCphone_getGroupCall$phone_getGroupCall alloc] init];
    request.call = [reference inputGroupCall];
    request.limit = limit;

    return [[[TGTelegramNetworking instance] requestSignal:request] mapToSignal:^SSignal *(id next)
    {
        if (![next isKindOfClass:[TLphone_GroupCall class]])
            return [SSignal fail:nil];

        TLphone_GroupCall *groupCall = (TLphone_GroupCall *)next;
        [TGGroupCallSignals processUsers:groupCall.users chats:groupCall.chats];
        TGGroupCallInfo *info = [TGGroupCallInfo infoWithGroupCall:groupCall.call];
        if (info == nil)
            return [SSignal fail:@"GROUPCALL_DISCARDED"];
        TGGroupCallParticipantsPage *page = [TGGroupCallSignals pageWithParticipants:groupCall.participants nextOffset:groupCall.participants_next_offset totalCount:info.participantsCount version:info.version];
        return [SSignal single:[[TGGroupCallFullInfo alloc] initWithInfo:info participants:page]];
    }];
}

+ (SSignal *)participantsWithReference:(TGGroupCallReference *)reference sources:(NSArray *)sources offset:(NSString *)offset limit:(int32_t)limit
{
    TLRPCphone_getGroupParticipants$phone_getGroupParticipants *request = [[TLRPCphone_getGroupParticipants$phone_getGroupParticipants alloc] init];
    request.call = [reference inputGroupCall];
    request.ids = @[];

    NSMutableArray *convertedSources = [[NSMutableArray alloc] init];
    for (NSNumber *source in sources)
        [convertedSources addObject:[NSNumber numberWithInt:(int32_t)[source unsignedIntValue]]];
    request.sources = convertedSources;
    request.offset = offset != nil ? offset : @"";
    request.limit = limit;

    return [[[TGTelegramNetworking instance] requestSignal:request] mapToSignal:^SSignal *(id next)
    {
        if (![next isKindOfClass:[TLphone_GroupParticipants class]])
            return [SSignal fail:nil];

        TLphone_GroupParticipants *page = (TLphone_GroupParticipants *)next;
        [TGGroupCallSignals processUsers:page.users chats:page.chats];
        TGGroupCallParticipantsPage *result = [TGGroupCallSignals pageWithParticipants:page.participants nextOffset:page.next_offset totalCount:page.count version:page.version];
        return [SSignal single:result];
    }];
}

+ (SSignal *)joinGroupCallWithReference:(TGGroupCallReference *)reference joinAsPeerId:(int64_t)joinAsPeerId muted:(bool)muted inviteHash:(NSString *)inviteHash payload:(NSString *)payload
{
    TLRPCphone_joinGroupCall$phone_joinGroupCall *request = [[TLRPCphone_joinGroupCall$phone_joinGroupCall alloc] init];
    int32_t flags = 4;
    if (muted)
        flags = 5;
    if (inviteHash.length != 0)
        flags |= 2;
    request.flags = flags;
    request.call = [reference inputGroupCall];
    request.join_as = [self inputPeerForPeerId:joinAsPeerId];
    request.invite_hash = inviteHash;

    TLDataJSON$dataJSON *params = [[TLDataJSON$dataJSON alloc] init];
    params.data = payload;
    request.params = params;

    return [[self updatesRequest:request] mapToSignal:^SSignal *(id next)
    {
        TGGroupCallInfo *info = nil;
        NSString *responseParams = nil;
        for (TLUpdate *update in [TGGroupCallSignals updatesFromUpdates:next])
        {
            if ([update isKindOfClass:[TLUpdate$updateGroupCall class]])
            {
                info = [TGGroupCallInfo infoWithGroupCall:((TLUpdate$updateGroupCall *)update).call];
            }
            else if ([update isKindOfClass:[TLUpdate$updateGroupCallConnection class]])
            {
                TLUpdate$updateGroupCallConnection *connectionUpdate = (TLUpdate$updateGroupCallConnection *)update;
                if ((connectionUpdate.flags & 1) == 0)
                {
                    TLDataJSON *updateParams = connectionUpdate.params;
                    if ([updateParams isKindOfClass:[TLDataJSON class]])
                        responseParams = updateParams.data;
                }
            }
        }
        if (info == nil || responseParams == nil)
            return [SSignal fail:nil];

        int32_t connectionMode = 0;
        bool isExternalStream = false;
        NSData *paramsData = [responseParams dataUsingEncoding:NSUTF8StringEncoding];
        id json = paramsData != nil ? [NSJSONSerialization JSONObjectWithData:paramsData options:0 error:nil] : nil;
        if ([json isKindOfClass:[NSDictionary class]])
        {
            NSDictionary *paramsDictionary = (NSDictionary *)json;
            id stream = paramsDictionary[@"stream"];
            if ([stream respondsToSelector:@selector(boolValue)] && [stream boolValue])
            {
                connectionMode = 1;
                id rtmp = paramsDictionary[@"rtmp"];
                if ([rtmp respondsToSelector:@selector(boolValue)] && [rtmp boolValue])
                    isExternalStream = true;
            }
        }
        else
        {
            connectionMode = 1;
        }
        return [SSignal single:[[TGGroupCallJoinResult alloc] initWithInfo:info params:responseParams connectionMode:connectionMode isExternalStream:isExternalStream]];
    }];
}

+ (SSignal *)leaveGroupCallWithReference:(TGGroupCallReference *)reference source:(uint32_t)source
{
    TLRPCphone_leaveGroupCall$phone_leaveGroupCall *request = [[TLRPCphone_leaveGroupCall$phone_leaveGroupCall alloc] init];
    request.call = [reference inputGroupCall];
    request.source = (int32_t)source;
    return [self updatesRequest:request];
}

+ (SSignal *)discardGroupCallWithReference:(TGGroupCallReference *)reference
{
    TLRPCphone_discardGroupCall$phone_discardGroupCall *request = [[TLRPCphone_discardGroupCall$phone_discardGroupCall alloc] init];
    request.call = [reference inputGroupCall];
    return [self updatesRequest:request];
}

+ (SSignal *)editParticipantWithReference:(TGGroupCallReference *)reference peerId:(int64_t)peerId muted:(NSNumber *)muted volume:(NSNumber *)volume raiseHand:(NSNumber *)raiseHand
{
    TLRPCphone_editGroupCallParticipant$phone_editGroupCallParticipant *request = [[TLRPCphone_editGroupCallParticipant$phone_editGroupCallParticipant alloc] init];
    int32_t flags = 0;
    if (muted != nil)
    {
        request.muted = muted.boolValue;
        flags = 1;
    }
    if (volume != nil)
    {
        request.volume = volume.intValue;
        flags |= 2;
    }
    if (raiseHand != nil)
    {
        request.raise_hand = raiseHand.boolValue;
        flags |= 4;
    }
    request.flags = flags;
    request.call = [reference inputGroupCall];
    request.participant = [self inputPeerForPeerId:peerId];
    return [self updatesRequest:request];
}

+ (SSignal *)toggleJoinMutedWithReference:(TGGroupCallReference *)reference joinMuted:(bool)joinMuted
{
    TLRPCphone_toggleGroupCallSettings$phone_toggleGroupCallSettings *request = [[TLRPCphone_toggleGroupCallSettings$phone_toggleGroupCallSettings alloc] init];
    request.flags = 1;
    request.call = [reference inputGroupCall];
    request.join_muted = joinMuted;
    return [self updatesRequest:request];
}

+ (SSignal *)editTitleWithReference:(TGGroupCallReference *)reference title:(NSString *)title
{
    TLRPCphone_editGroupCallTitle$phone_editGroupCallTitle *request = [[TLRPCphone_editGroupCallTitle$phone_editGroupCallTitle alloc] init];
    request.call = [reference inputGroupCall];
    request.title = title != nil ? title : @"";
    return [self updatesRequest:request];
}

+ (SSignal *)joinAsPeerIdsForPeerId:(int64_t)peerId
{
    TLRPCphone_getGroupCallJoinAs$phone_getGroupCallJoinAs *request = [[TLRPCphone_getGroupCallJoinAs$phone_getGroupCallJoinAs alloc] init];
    request.peer = [self inputPeerForPeerId:peerId];
    return [[[TGTelegramNetworking instance] requestSignal:request] map:^id(id next)
    {
        NSMutableArray *peerIds = [[NSMutableArray alloc] init];
        if ([next isKindOfClass:[TLphone_JoinAsPeers class]])
        {
            TLphone_JoinAsPeers *peers = (TLphone_JoinAsPeers *)next;
            [TGGroupCallSignals processUsers:peers.users chats:peers.chats];
            for (TLPeer *peer in peers.peers)
            {
                int64_t resolvedPeerId = TGGroupCallSignalsPeerIdForPeer(peer);
                if (resolvedPeerId != 0)
                    [peerIds addObject:[NSNumber numberWithLongLong:resolvedPeerId]];
            }
        }
        return peerIds;
    }];
}

+ (SSignal *)checkGroupCallWithReference:(TGGroupCallReference *)reference sources:(NSArray *)sources
{
    TLRPCphone_checkGroupCall$phone_checkGroupCall *request = [[TLRPCphone_checkGroupCall$phone_checkGroupCall alloc] init];
    request.call = [reference inputGroupCall];
    NSMutableArray *convertedSources = [[NSMutableArray alloc] init];
    for (NSNumber *source in sources)
        [convertedSources addObject:[NSNumber numberWithInt:(int32_t)[source unsignedIntValue]]];
    request.sources = convertedSources;

    return [[[TGTelegramNetworking instance] requestSignal:request] map:^id(id next)
    {
        NSMutableArray *result = [[NSMutableArray alloc] init];
        if ([next isKindOfClass:[NSArray class]])
        {
            for (id value in (NSArray *)next)
                [result addObject:[NSNumber numberWithUnsignedInt:(uint32_t)[value intValue]]];
        }
        return result;
    }];
}

+ (SSignal *)inviteUserIds:(NSArray *)userIds reference:(TGGroupCallReference *)reference
{
    TLRPCphone_inviteToGroupCall$phone_inviteToGroupCall *request = [[TLRPCphone_inviteToGroupCall$phone_inviteToGroupCall alloc] init];
    request.call = [reference inputGroupCall];
    NSMutableArray *users = [[NSMutableArray alloc] init];
    for (NSNumber *userId in userIds)
    {
        TGUser *user = [TGDatabaseInstance() loadUser:[userId longLongValue]];
        if (user != nil)
        {
            TLInputUser$inputUser *inputUser = [[TLInputUser$inputUser alloc] init];
            inputUser.user_id = TGPeerIdIsUser(user.uid) ? user.uid : 0;
            inputUser.access_hash = user.phoneNumberHash;
            [users addObject:inputUser];
        }
    }
    request.users = users;
    return [self updatesRequest:request];
}

+ (SSignal *)exportInviteLinkWithReference:(TGGroupCallReference *)reference canSelfUnmute:(bool)canSelfUnmute
{
    TLRPCphone_exportGroupCallInvite$phone_exportGroupCallInvite *request = [[TLRPCphone_exportGroupCallInvite$phone_exportGroupCallInvite alloc] init];
    request.flags = canSelfUnmute ? 1 : 0;
    request.call = [reference inputGroupCall];
    return [[[TGTelegramNetworking instance] requestSignal:request] map:^id(id next)
    {
        if ([next isKindOfClass:[TLphone_ExportedGroupCallInvite class]])
            return ((TLphone_ExportedGroupCallInvite *)next).link;
        return nil;
    }];
}

+ (SSignal *)toggleStartSubscriptionWithReference:(TGGroupCallReference *)reference subscribed:(bool)subscribed
{
    TLRPCphone_toggleGroupCallStartSubscription$phone_toggleGroupCallStartSubscription *request = [[TLRPCphone_toggleGroupCallStartSubscription$phone_toggleGroupCallStartSubscription alloc] init];
    request.call = [reference inputGroupCall];
    request.subscribed = subscribed;
    return [self updatesRequest:request];
}

+ (SSignal *)startScheduledGroupCallWithReference:(TGGroupCallReference *)reference
{
    TLRPCphone_startScheduledGroupCall$phone_startScheduledGroupCall *request = [[TLRPCphone_startScheduledGroupCall$phone_startScheduledGroupCall alloc] init];
    request.call = [reference inputGroupCall];
    return [self updatesRequest:request];
}

+ (SSignal *)streamChannelsWithReference:(TGGroupCallReference *)reference
{
    TLRPCphone_getGroupCallStreamChannels$phone_getGroupCallStreamChannels *request = [[TLRPCphone_getGroupCallStreamChannels$phone_getGroupCallStreamChannels alloc] init];
    request.call = [reference inputGroupCall];
    return [[TGTelegramNetworking instance] requestSignal:request];
}

+ (SSignal *)streamPartWithReference:(TGGroupCallReference *)reference datacenterId:(int32_t)datacenterId timestampMilliseconds:(int64_t)timestampMilliseconds durationMilliseconds:(int64_t)durationMilliseconds
{
    if (durationMilliseconds != 500 && durationMilliseconds != 1000)
        return [SSignal single:[[TGGroupCallStreamPart alloc] initWithTimestamp:timestampMilliseconds status:1 data:nil]];

    int32_t scale = durationMilliseconds == 500 ? 1 : 0;

    TLInputFileLocation$inputGroupCallStream *location = [[TLInputFileLocation$inputGroupCallStream alloc] init];
    location.flags = 0;
    location.call = [reference inputGroupCall];
    location.time_ms = timestampMilliseconds;
    location.scale = scale;

    TLRPCupload_getFile$upload_getFile *request = [[TLRPCupload_getFile$upload_getFile alloc] init];
    request.flags = 0;
    request.location = location;
    request.offset = 0;
    request.limit = 0x20000;

    int32_t targetDatacenterId = datacenterId;
    if (targetDatacenterId <= 0)
        targetDatacenterId = [[TGTelegramNetworking instance] masterDatacenterId];

    SSignal *workerSignal = [[TGTelegramNetworking instance] downloadWorkerForDatacenterId:targetDatacenterId type:TGNetworkMediaTypeTagAudio];
    SSignal *dataSignal = [workerSignal mapToSignal:^SSignal *(id worker)
    {
        return [[[[TGTelegramNetworking instance] requestSignal:request worker:worker] filter:^bool(id next)
        {
            return [next isKindOfClass:[TLupload_File$upload_file class]];
        }] take:1];
    }];
    SSignal *partSignal = [dataSignal map:^id(id next)
    {
        if ([next isKindOfClass:[TLupload_File$upload_file class]])
        {
            NSData *bytes = ((TLupload_File$upload_file *)next).bytes;
            return [[TGGroupCallStreamPart alloc] initWithTimestamp:timestampMilliseconds status:0 data:bytes];
        }
        return [[TGGroupCallStreamPart alloc] initWithTimestamp:timestampMilliseconds status:1 data:nil];
    }];
    return [partSignal catch:^SSignal *(id error)
    {
        NSString *errorType = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
        int32_t status = 3;
        if (![errorType isEqualToString:@"GROUPCALL_JOIN_MISSING"])
        {
            if ([errorType hasPrefix:@"FLOOD_WAIT"])
            {
                status = 1;
            }
            else
            {
                status = 2;
                if ([errorType isEqualToString:@"TIME_TOO_BIG"])
                    status = 1;
            }
        }
        return [SSignal single:[[TGGroupCallStreamPart alloc] initWithTimestamp:timestampMilliseconds status:status data:nil]];
    }];
}

@end
