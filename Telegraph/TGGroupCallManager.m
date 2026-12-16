#import "TGGroupCallManager.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import <objc/runtime.h>

#import "../OnegramPlatform/OGPlatformDispatch.h"

#import "TL/TLMetaScheme.h"
#import "TGTelegramNetworking.h"
#import "TGTelegraph.h"
#import "TGDatabase.h"

#import "TGGroupCallFullInfo.h"
#import "TGGroupCallInfo.h"
#import "TGGroupCallManager.h"
#import "TGGroupCallParticipant.h"
#import "TGGroupCallParticipantsPage.h"
#import "TGGroupCallReference.h"
#import "TGGroupCallSession.h"
#import "TGGroupCallSignals.h"
#import "TGGroupCallSummary.h"

static int64_t TGGroupCallManagerPeerIdForPeer(TLPeer *peer)
{
    if ([peer isKindOfClass:[TLPeer$peerUser class]])
        return TGPeerIdFromUserId(((TLPeer$peerUser *)peer).user_id);
    if ([peer isKindOfClass:[TLPeer$peerChat class]])
        return TGPeerIdFromGroupId(((TLPeer$peerChat *)peer).chat_id);
    if ([peer isKindOfClass:[TLPeer$peerChannel class]])
        return TGPeerIdFromChannelId(((TLPeer$peerChannel *)peer).channel_id);
    return 0;
}

@implementation TGGroupCallManager
{
    NSMutableDictionary *_references;
    NSMutableDictionary *_defaultJoinAsPeerIds;
    NSMutableDictionary *_summaries;
    NSMutableDictionary *_summaryVariables;
    NSMutableDictionary *_summaryDisposables;
    NSMutableDictionary *_summaryFetchTimestamps;
    NSMutableDictionary *_fullChatDisposables;
    NSMutableDictionary *_fullChatFetchTimestamps;
    SVariable *_currentSessionVariable;
}

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        _references = [[NSMutableDictionary alloc] init];
        _defaultJoinAsPeerIds = [[NSMutableDictionary alloc] init];
        _summaries = [[NSMutableDictionary alloc] init];
        _summaryVariables = [[NSMutableDictionary alloc] init];
        _summaryDisposables = [[NSMutableDictionary alloc] init];
        _summaryFetchTimestamps = [[NSMutableDictionary alloc] init];
        _fullChatDisposables = [[NSMutableDictionary alloc] init];
        _fullChatFetchTimestamps = [[NSMutableDictionary alloc] init];
        _currentSessionVariable = [[SVariable alloc] init];
        [_currentSessionVariable set:[SSignal single:[NSNull null]]];
    }
    return self;
}

- (void)dealloc
{
    for (SMetaDisposable *disposable in _summaryDisposables.allValues)
        [disposable dispose];
    for (SMetaDisposable *disposable in _fullChatDisposables.allValues)
        [disposable dispose];
}

- (SSignal *)currentSessionSignal
{
    return [_currentSessionVariable signal];
}

- (SVariable *)summaryVariableForPeerId:(int64_t)peerId
{
    NSNumber *key = @(peerId);
    SVariable *variable = _summaryVariables[key];
    if (variable == nil)
    {
        variable = [[SVariable alloc] init];
        id existing = _summaries[key];
        [variable set:[SSignal single:existing != nil ? existing : [NSNull null]]];
        _summaryVariables[key] = variable;
    }
    return variable;
}

- (void)setSummary:(TGGroupCallSummary *)summary forPeerId:(int64_t)peerId
{
    NSNumber *key = @(peerId);
    if (summary != nil)
        _summaries[key] = summary;
    else
        [_summaries removeObjectForKey:key];

    SVariable *variable = _summaryVariables[key];
    if (variable != nil)
        [variable set:[SSignal single:summary != nil ? summary : [NSNull null]]];
}

- (SSignal *)groupCallSummaryForPeerId:(int64_t)peerId
{
    if (peerId == 0)
        return [SSignal single:[NSNull null]];

    SVariable *variable = [self summaryVariableForPeerId:peerId];
    [self refreshGroupCallForPeerId:peerId];
    return [variable signal];
}

- (TGGroupCallReference *)activeGroupCallReferenceForPeerId:(int64_t)peerId
{
    return _references[@(peerId)];
}

- (int64_t)defaultJoinAsPeerIdForPeerId:(int64_t)peerId
{
    return [_defaultJoinAsPeerIds[@(peerId)] longLongValue];
}

- (void)removeGroupCallForPeerId:(int64_t)peerId
{
    NSNumber *key = @(peerId);
    [_references removeObjectForKey:key];
    [_summaryFetchTimestamps removeObjectForKey:key];
    SMetaDisposable *disposable = _summaryDisposables[key];
    [disposable dispose];
    [_summaryDisposables removeObjectForKey:key];
    [self setSummary:nil forPeerId:peerId];
}

- (void)updateGroupCallReference:(TGGroupCallReference *)reference defaultJoinAsPeerId:(int64_t)defaultJoinAsPeerId forPeerId:(int64_t)peerId
{
    TGDispatchOnMainThread(^
    {
        if (peerId != 0)
        {
            NSNumber *key = @(peerId);
            if (defaultJoinAsPeerId != 0)
                _defaultJoinAsPeerIds[key] = @(defaultJoinAsPeerId);
            else
                [_defaultJoinAsPeerIds removeObjectForKey:key];

            TGGroupCallReference *currentReference = _references[key];
            TGGroupCallSummary *summary = _summaries[key];
            if (reference == nil)
            {
                if (currentReference != nil)
                    [self removeGroupCallForPeerId:peerId];
                return;
            }

            if (currentReference == nil || currentReference.callId != reference.callId)
            {
                _references[key] = reference;
                [_summaryFetchTimestamps removeObjectForKey:key];
                summary = _summaries[key];
                if (summary != nil && summary.info.callId != reference.callId)
                    [self setSummary:nil forPeerId:peerId];
            }

            if (_summaryVariables[key] != nil)
                [self fetchSummaryForPeerId:peerId force:false];
        }
    });
}

- (void)refreshGroupCallForPeerId:(int64_t)peerId
{
    NSNumber *key = @(peerId);
    NSTimeInterval now = CFAbsoluteTimeGetCurrent();
    NSNumber *timestamp = _fullChatFetchTimestamps[key];
    if (TGPeerIdIsGroup(peerId))
    {
        if (_fullChatDisposables[key] == nil && (timestamp == nil || now - timestamp.doubleValue >= 10.0))
        {
            _fullChatFetchTimestamps[key] = @(now);
            SMetaDisposable *disposable = [[SMetaDisposable alloc] init];
            _fullChatDisposables[key] = disposable;

            TLRPCmessages_getFullChat$messages_getFullChat *request = [[TLRPCmessages_getFullChat$messages_getFullChat alloc] init];
            request.chat_id = -peerId;

            __weak TGGroupCallManager *weakSelf = self;
            id<SDisposable> signalDisposable = [[[[TGTelegramNetworking instance] requestSignal:request] deliverOn:[SQueue mainQueue]] startWithNext:^(TLmessages_ChatFull *next)
            {
                TGGroupCallManager *strongSelf = weakSelf;
                if (strongSelf != nil && [next isKindOfClass:[TLmessages_ChatFull class]])
                {
                    TLChatFull *fullChat = next.full_chat;
                    if (fullChat != nil)
                    {
                        TLInputGroupCall *inputGroupCall = objc_getAssociatedObject(fullChat, NSSelectorFromString(@"tg_ios6_groupCall"));
                        TLPeer *defaultJoinAs = objc_getAssociatedObject(fullChat, NSSelectorFromString(@"tg_ios6_groupCallDefaultJoinAs"));
                        TGGroupCallReference *reference = [TGGroupCallReference referenceWithInputGroupCall:inputGroupCall];
                        int64_t joinAsPeerId = [defaultJoinAs isKindOfClass:[TLPeer class]] ? TGGroupCallManagerPeerIdForPeer(defaultJoinAs) : 0;
                        [strongSelf updateGroupCallReference:reference defaultJoinAsPeerId:joinAsPeerId forPeerId:peerId];
                    }
                }
            } error:^(__unused id error)
            {
                TGGroupCallManager *strongSelf = weakSelf;
                if (strongSelf != nil)
                {
                    [strongSelf->_fullChatDisposables removeObjectForKey:key];
                    [strongSelf->_fullChatFetchTimestamps removeObjectForKey:key];
                }
            } completed:^
            {
                TGGroupCallManager *strongSelf = weakSelf;
                if (strongSelf != nil)
                    [strongSelf->_fullChatDisposables removeObjectForKey:key];
            }];
            [disposable setDisposable:signalDisposable];
        }
    }
    [self fetchSummaryForPeerId:peerId force:false];
}

- (void)fetchSummaryForPeerId:(int64_t)peerId force:(bool)force
{
    NSNumber *key = @(peerId);
    TGGroupCallReference *reference = _references[key];
    if (reference == nil)
        return;

    NSTimeInterval now = CFAbsoluteTimeGetCurrent();
    NSNumber *timestamp = _summaryFetchTimestamps[key];
    if (timestamp == nil || force || now - timestamp.doubleValue >= 10.0)
    {
        _summaryFetchTimestamps[key] = @(now);
        SMetaDisposable *disposable = _summaryDisposables[key];
        if (disposable == nil)
        {
            disposable = [[SMetaDisposable alloc] init];
            _summaryDisposables[key] = disposable;
        }

        __weak TGGroupCallManager *weakSelf = self;
        id<SDisposable> signalDisposable = [[[TGGroupCallSignals groupCallWithReference:reference limit:3] deliverOn:[SQueue mainQueue]] startWithNext:^(TGGroupCallFullInfo *fullInfo)
        {
            TGGroupCallManager *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;

            TGGroupCallReference *currentReference = strongSelf->_references[key];
            if (currentReference.callId != reference.callId)
                return;

            NSMutableArray *topParticipantPeerIds = [[NSMutableArray alloc] init];
            for (TGGroupCallParticipant *participant in fullInfo.participants.participants)
            {
                if (topParticipantPeerIds.count > 2)
                    break;
                [topParticipantPeerIds addObject:@(participant.peerId)];
            }
            TGGroupCallSummary *summary = [[TGGroupCallSummary alloc] initWithPeerId:peerId info:fullInfo.info topParticipantPeerIds:topParticipantPeerIds];
            [strongSelf setSummary:summary forPeerId:peerId];
        } error:^(id error)
        {
            TGGroupCallManager *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;

            NSString *errorType = [error isKindOfClass:[NSString class]] ? error : [[TGTelegramNetworking instance] extractNetworkErrorType:error];
            if ([errorType isEqualToString:@"GROUPCALL_DISCARDED"] || [errorType isEqualToString:@"GROUPCALL_INVALID"])
                [strongSelf removeGroupCallForPeerId:peerId];
            else
                [strongSelf->_summaryFetchTimestamps removeObjectForKey:key];
        } completed:nil];
        [disposable setDisposable:signalDisposable];
    }
}

- (int64_t)peerIdForCallId:(int64_t)callId
{
    for (NSNumber *peerId in _references)
    {
        if ([_references[peerId] callId] == callId)
            return [peerId longLongValue];
    }
    if (_currentSession != nil && _currentSession.reference.callId == callId)
        return _currentSession.peerId;
    return 0;
}

- (void)handleGroupCallUpdate:(TLUpdate *)update
{
    if (![update isKindOfClass:[TLUpdate$updateGroupCall class]])
        return;

    TLUpdate$updateGroupCall *groupCallUpdate = (TLUpdate$updateGroupCall *)update;
    int64_t peerId = 0;
    if ((groupCallUpdate.flags & 2) != 0)
        peerId = TGGroupCallManagerPeerIdForPeer(groupCallUpdate.peer);

    int64_t callId = 0;
    TGGroupCallInfo *info = nil;
    if ([groupCallUpdate.call isKindOfClass:[TLGroupCall$groupCallDiscarded class]])
        callId = ((TLGroupCall$groupCallDiscarded *)groupCallUpdate.call).n_id;
    else
    {
        info = [TGGroupCallInfo infoWithGroupCall:groupCallUpdate.call];
        callId = info.callId;
    }

    if (callId == 0)
        return;

    TGDispatchOnMainThread(^
    {
        int64_t resolvedPeerId = peerId;
        if (resolvedPeerId == 0)
            resolvedPeerId = [self peerIdForCallId:callId];

        if (_currentSession != nil && _currentSession.reference.callId == callId)
        {
            if (info != nil)
                [_currentSession handleGroupCallInfo:info];
            else
                [_currentSession handleGroupCallDiscarded];
        }

        if (resolvedPeerId != 0)
        {
            NSNumber *key = @(resolvedPeerId);
            if (info != nil)
            {
                TGGroupCallSummary *summary = _summaries[key];
                if (summary != nil && summary.info.callId != callId)
                    summary = nil;

                TGGroupCallInfo *mergedInfo = info;
                if (info.isMin && summary != nil)
                    mergedInfo = [info infoByMergingMinInfo:summary.info];

                _references[key] = [mergedInfo reference];
                TGGroupCallSummary *newSummary = [[TGGroupCallSummary alloc] initWithPeerId:resolvedPeerId info:mergedInfo topParticipantPeerIds:summary != nil ? summary.topParticipantPeerIds : nil];
                [self setSummary:newSummary forPeerId:resolvedPeerId];

                if (summary == nil && _summaryVariables[key] != nil)
                    [self fetchSummaryForPeerId:resolvedPeerId force:true];
            }
            else
            {
                if ([_references[key] callId] == callId)
                    [self removeGroupCallForPeerId:resolvedPeerId];
            }
        }
    });
}

- (void)handleGroupCallParticipantsUpdate:(TLUpdate *)update
{
    if (![update isKindOfClass:[TLUpdate$updateGroupCallParticipants class]])
        return;

    TLUpdate$updateGroupCallParticipants *participantsUpdate = (TLUpdate$updateGroupCallParticipants *)update;
    TGGroupCallReference *reference = [TGGroupCallReference referenceWithInputGroupCall:participantsUpdate.call];
    if (reference == nil)
        return;

    NSMutableArray *participants = [[NSMutableArray alloc] init];
    for (id participant in participantsUpdate.participants)
    {
        if ([participant isKindOfClass:[TLGroupCallParticipant class]])
        {
            TGGroupCallParticipant *converted = [TGGroupCallParticipant participantWithGroupCallParticipant:participant];
            if (converted != nil)
                [participants addObject:converted];
            OGPlatformDiagnosticLog(@"GROUPCALL participants.update call=%lld version=%d peer=%lld flags=0x%x source=%u", reference.callId, participantsUpdate.version, converted.peerId, ((TLGroupCallParticipant *)participant).flags, ((TLGroupCallParticipant *)participant).source);
        }
    }

    int32_t version = participantsUpdate.version;
    TGDispatchOnMainThread(^
    {
        if (_currentSession != nil && _currentSession.reference.callId == reference.callId)
            [_currentSession handleParticipants:participants version:version];

        int64_t peerId = [self peerIdForCallId:reference.callId];
        if (peerId != 0)
        {
            NSNumber *key = @(peerId);
            TGGroupCallSummary *summary = _summaries[key];
            if (summary != nil && summary.info.callId == reference.callId)
            {
                NSMutableArray *topParticipantPeerIds = [[NSMutableArray alloc] initWithArray:summary.topParticipantPeerIds];
                for (TGGroupCallParticipant *participant in participants)
                {
                    [topParticipantPeerIds removeObject:@(participant.peerId)];
                    if (!participant.left)
                        [topParticipantPeerIds insertObject:@(participant.peerId) atIndex:0];
                }
                while (topParticipantPeerIds.count >= 4)
                    [topParticipantPeerIds removeLastObject];

                if (![topParticipantPeerIds isEqualToArray:summary.topParticipantPeerIds])
                {
                    TGGroupCallSummary *newSummary = [[TGGroupCallSummary alloc] initWithPeerId:peerId info:summary.info topParticipantPeerIds:topParticipantPeerIds];
                    [self setSummary:newSummary forPeerId:peerId];
                }
            }
        }
    });
}

- (SSignal *)createGroupCallForPeerId:(int64_t)peerId title:(NSString *)title scheduleDate:(int32_t)scheduleDate
{
    __weak TGGroupCallManager *weakSelf = self;
    return [[[TGGroupCallSignals createGroupCallForPeerId:peerId title:title scheduleDate:scheduleDate] deliverOn:[SQueue mainQueue]] onNext:^(TGGroupCallInfo *info)
    {
        TGGroupCallManager *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;

        NSNumber *key = @(peerId);
        strongSelf->_references[key] = [info reference];
        TGGroupCallSummary *existingSummary = strongSelf->_summaries[key];
        NSArray *topParticipantPeerIds = nil;
        if (existingSummary != nil && existingSummary.info.callId == info.callId)
            topParticipantPeerIds = existingSummary.topParticipantPeerIds;
        TGGroupCallSummary *summary = [[TGGroupCallSummary alloc] initWithPeerId:peerId info:info topParticipantPeerIds:topParticipantPeerIds];
        [strongSelf setSummary:summary forPeerId:peerId];
    }];
}

- (TGGroupCallSession *)startSessionWithPeerId:(int64_t)peerId reference:(TGGroupCallReference *)reference joinAsPeerId:(int64_t)joinAsPeerId inviteHash:(NSString *)inviteHash
{
    if (reference == nil)
        return nil;

    if (_currentSession != nil)
    {
        if (_currentSession.reference.callId == reference.callId)
            return _currentSession;
        [_currentSession leave];
    }

    _references[@(peerId)] = reference;

    TGGroupCallSession *session = [[TGGroupCallSession alloc] initWithPeerId:peerId reference:reference joinAsPeerId:joinAsPeerId inviteHash:inviteHash];
    __weak TGGroupCallManager *weakSelf = self;
    __weak TGGroupCallSession *weakSession = session;
    session.ended = ^(int reason, id error)
    {
        TGGroupCallManager *strongSelf = weakSelf;
        TGGroupCallSession *strongSession = weakSession;
        if (strongSelf != nil && strongSelf->_currentSession == strongSession)
        {
            strongSelf->_currentSession = nil;
            [strongSelf->_currentSessionVariable set:[SSignal single:[NSNull null]]];
            if (reason == 1)
                [strongSelf removeGroupCallForPeerId:strongSession.peerId];
            else
                [strongSelf fetchSummaryForPeerId:strongSession.peerId force:true];
            if (strongSelf.sessionEnded != nil)
                strongSelf.sessionEnded(strongSession, reason, error);
        }
    };

    _currentSession = session;
    [_currentSessionVariable set:[SSignal single:session]];
    [session start];
    return session;
}

- (void)reset
{
    TGDispatchOnMainThread(^
    {
        TGGroupCallSession *session = _currentSession;
        _currentSession = nil;
        [session leave];
        [_currentSessionVariable set:[SSignal single:[NSNull null]]];

        for (SMetaDisposable *disposable in _summaryDisposables.allValues)
            [disposable dispose];
        for (SMetaDisposable *disposable in _fullChatDisposables.allValues)
            [disposable dispose];

        [_summaryDisposables removeAllObjects];
        [_fullChatDisposables removeAllObjects];
        [_summaryFetchTimestamps removeAllObjects];
        [_fullChatFetchTimestamps removeAllObjects];
        [_references removeAllObjects];
        [_defaultJoinAsPeerIds removeAllObjects];

        for (NSNumber *key in _summaries.allKeys)
            [self setSummary:nil forPeerId:[key longLongValue]];
    });
}

@end
