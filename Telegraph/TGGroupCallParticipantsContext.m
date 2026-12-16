#import "TGGroupCallParticipantsContext.h"

#import "../OnegramPlatform/OGPlatformDispatch.h"

#import "TGGroupCallSignals.h"
#import "TGGroupCallParticipant.h"
#import "TGGroupCallParticipantsPage.h"
#import "TGGroupCallVideoDescription.h"
#import "TGGroupCallParticipantsState.h"
#import "TGGroupCallParticipantsUpdate.h"
#import "TGGroupCallReference.h"


@implementation TGGroupCallParticipantsContext
{
    TGGroupCallReference *_reference;
    int64_t _myPeerId;
    bool _sortAscending;
    NSMutableArray *_participants;
    int32_t _totalCount;
    int32_t _version;
    NSString *_nextOffset;
    NSMutableArray *_updateQueue;
    bool _isLoading;
    bool _shouldResetFromServer;
    NSMutableSet *_missingSsrcs;
    int32_t _nextActivityRank;
    SMetaDisposable *_loadDisposable;
    STimer *_activityRankTimer;
}

- (instancetype)initWithReference:(TGGroupCallReference *)reference myPeerId:(int64_t)myPeerId sortAscending:(bool)sortAscending
{
    self = [super init];
    if (self != nil)
    {
        _reference = reference;
        _myPeerId = myPeerId;
        _sortAscending = sortAscending;
        _participants = [[NSMutableArray alloc] init];
        _nextOffset = @"";
        _updateQueue = [[NSMutableArray alloc] init];
        _missingSsrcs = [[NSMutableSet alloc] init];
        _loadDisposable = [[SMetaDisposable alloc] init];

        __weak TGGroupCallParticipantsContext *weakSelf = self;
        _activityRankTimer = [[STimer alloc] initWithTimeout:10.0 repeat:true completion:^
        {
            TGGroupCallParticipantsContext *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf resetStaleActivityRanks];
        } queue:[SQueue mainQueue]];
        [_activityRankTimer start];
    }
    return self;
}

- (void)dealloc
{
    [_loadDisposable dispose];
    [_activityRankTimer invalidate];
}

- (TGGroupCallParticipantsState *)state
{
    NSArray *participants = [_participants copy];
    return [[TGGroupCallParticipantsState alloc] initWithParticipants:participants totalCount:_totalCount version:_version hasMore:_nextOffset.length != 0];
}

- (void)notifyStateUpdated
{
    if (_stateUpdated != nil)
    {
        TGGroupCallParticipantsState *state = [self state];
        _stateUpdated(state);
    }
}

- (int)compareParticipant:(TGGroupCallParticipant *)participant with:(TGGroupCallParticipant *)other
{
    if (participant.isMutedByAdmin != other.isMutedByAdmin)
        return participant.isMutedByAdmin ? 1 : -1;

    if (participant.activityRank < 0 || other.activityRank < 0)
    {
        if (participant.activityRank >= 0)
            return -1;
        if (other.activityRank >= 0)
            return 1;
    }
    else if (participant.activityRank != other.activityRank)
    {
        return participant.activityRank < other.activityRank ? -1 : 1;
    }

    if (participant.activityTimestamp > 0.0 && other.activityTimestamp > 0.0)
    {
        if (participant.activityTimestamp != other.activityTimestamp)
            return participant.activityTimestamp > other.activityTimestamp ? -1 : 1;
    }
    else
    {
        if (participant.activityTimestamp > 0.0)
            return -1;
        if (other.activityTimestamp > 0.0)
            return 1;
    }

    if (participant.raiseHandRating != 0 && other.raiseHandRating != 0)
    {
        if (participant.raiseHandRating != other.raiseHandRating)
            return participant.raiseHandRating > other.raiseHandRating ? -1 : 1;
    }
    else
    {
        if (participant.raiseHandRating != 0)
            return -1;
        if (other.raiseHandRating != 0)
            return 1;
    }

    if (participant.joinDate == other.joinDate)
    {
        if (participant.peerId == other.peerId)
            return 0;
        return participant.peerId < other.peerId ? -1 : 1;
    }
    if (_sortAscending)
        return participant.joinDate < other.joinDate ? -1 : 1;
    return participant.joinDate > other.joinDate ? -1 : 1;
}

- (void)sortParticipants
{
    __weak TGGroupCallParticipantsContext *weakSelf = self;
    [_participants sortUsingComparator:^NSComparisonResult(id participant, id other)
    {
        TGGroupCallParticipantsContext *strongSelf = weakSelf;
        if (strongSelf == nil)
            return NSOrderedSame;
        return (NSComparisonResult)[strongSelf compareParticipant:participant with:other];
    }];
}

- (int)indexOfPeerId:(int64_t)peerId
{
    for (NSUInteger index = 0; index < _participants.count; index++)
    {
        TGGroupCallParticipant *participant = _participants[index];
        if (participant.peerId == peerId)
            return (int)index;
    }
    return (int)NSNotFound;
}

- (void)mergeParticipants:(NSArray *)participants
{
    for (TGGroupCallParticipant *participant in participants)
    {
        int index = [self indexOfPeerId:participant.peerId];
        if (index == (int)NSNotFound)
        {
            [_participants addObject:participant];
        }
        else
        {
            TGGroupCallParticipant *existing = _participants[index];
            TGGroupCallParticipant *merged = [participant participantByMergingLocalStateFrom:existing];
            [_participants setObject:merged atIndexedSubscript:index];
        }
    }
    [self sortParticipants];
}

- (void)resetWithParticipants:(NSArray *)participants nextOffset:(NSString *)nextOffset totalCount:(int32_t)totalCount version:(int32_t)version
{
    NSArray *oldParticipants = [_participants copy];
    [_participants removeAllObjects];
    for (TGGroupCallParticipant *participant in participants)
    {
        TGGroupCallParticipant *existing = nil;
        for (TGGroupCallParticipant *oldParticipant in oldParticipants)
        {
            if (oldParticipant.peerId == participant.peerId)
            {
                existing = oldParticipant;
                break;
            }
        }
        TGGroupCallParticipant *merged = [participant participantByMergingLocalStateFrom:existing];
        [_participants addObject:merged];
    }
    [self sortParticipants];
    _nextOffset = nextOffset != nil ? nextOffset : @"";
    _totalCount = MAX(totalCount, (int32_t)_participants.count);
    _version = version;
    OGPlatformDiagnosticLog(@"GROUPCALL participants.reset version=%d count=%d queued=%d", version, (int)_participants.count, (int)_updateQueue.count);
    [self notifyStateUpdated];
    [self processUpdates];
}

- (void)setSortAscending:(bool)sortAscending
{
    if (_sortAscending != sortAscending)
    {
        _sortAscending = sortAscending;
        [self sortParticipants];
        [self notifyStateUpdated];
    }
}

- (void)setMyPeerId:(int64_t)myPeerId
{
    _myPeerId = myPeerId;
}

- (void)setTotalCount:(int32_t)totalCount
{
    totalCount = MAX(totalCount, (int32_t)_participants.count);
    if (_totalCount != totalCount)
    {
        _totalCount = totalCount;
        [self notifyStateUpdated];
    }
}

- (void)addParticipantsUpdate:(NSArray *)participants version:(int32_t)version
{
    TGGroupCallParticipantsUpdate *update = [[TGGroupCallParticipantsUpdate alloc] init];
    update.participants = participants;
    update.version = version;
    [_updateQueue addObject:update];
    [self processUpdates];
}

- (void)processUpdates
{
    bool changed = false;
    while (_updateQueue.count != 0)
    {
        if (_isLoading)
            break;

        TGGroupCallParticipantsUpdate *update = _updateQueue[0];
        [_updateQueue removeObjectAtIndex:0];

        bool versioned = false;
        for (TGGroupCallParticipant *participant in update.participants)
        {
            if (participant.versioned)
            {
                versioned = true;
                break;
            }
        }

        if (update.version < _version)
        {
            OGPlatformDiagnosticLog(@"GROUPCALL participants.skip version=%d current=%d versioned=%d", update.version, _version, versioned ? 1 : 0);
            continue;
        }
        if (versioned && update.version > _version + 1)
        {
            OGPlatformDiagnosticLog(@"GROUPCALL participants.resync version=%d current=%d", update.version, _version);
            [self resetFromServer];
            return;
        }

        OGPlatformDiagnosticLog(@"GROUPCALL participants.apply version=%d current=%d versioned=%d", update.version, _version, versioned ? 1 : 0);

        for (TGGroupCallParticipant *participant in update.participants)
        {
            int index = [self indexOfPeerId:participant.peerId];
            if (participant.left)
            {
                if (index == (int)NSNotFound)
                {
                    if (!versioned)
                        continue;
                }
                else
                {
                    [_participants removeObjectAtIndex:index];
                }
                _totalCount = MAX(0, _totalCount - 1);
            }
            else
            {
                if (index == (int)NSNotFound)
                {
                    [_participants addObject:participant];
                    if (participant.justJoined)
                    {
                        _totalCount++;
                        if (_memberJoined != nil)
                            _memberJoined(participant.peerId);
                    }
                }
                else
                {
                    TGGroupCallParticipant *existing = _participants[index];
                    TGGroupCallParticipant *merged = [participant participantByMergingLocalStateFrom:existing];
                    [_participants setObject:merged atIndexedSubscript:index];
                }
            }
        }
        _totalCount = MAX(_totalCount, (int32_t)_participants.count);
        changed = true;
        if (versioned)
            _version = update.version;
    }

    if (changed)
    {
        [self sortParticipants];
        [self notifyStateUpdated];
    }
}

- (void)resetFromServer
{
    if (_isLoading)
    {
        _shouldResetFromServer = true;
        return;
    }
    _isLoading = true;
    _shouldResetFromServer = false;
    [_updateQueue removeAllObjects];

    __weak TGGroupCallParticipantsContext *weakSelf = self;
    id<SDisposable> disposable = [[[TGGroupCallSignals participantsWithReference:_reference sources:@[] offset:@"" limit:100] deliverOn:[SQueue mainQueue]] startWithNext:^(TGGroupCallParticipantsPage *page)
    {
        TGGroupCallParticipantsContext *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_isLoading = false;
            [strongSelf resetWithParticipants:page.participants nextOffset:page.nextOffset totalCount:page.totalCount version:page.version];
            [strongSelf continueAfterLoading];
        }
    } error:^(__unused id error)
    {
        TGGroupCallParticipantsContext *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_isLoading = false;
            [strongSelf continueAfterLoading];
        }
    } completed:nil];
    [_loadDisposable setDisposable:disposable];
}

- (void)continueAfterLoading
{
    if (_shouldResetFromServer)
        [self resetFromServer];
    else if (_missingSsrcs.count != 0)
        [self loadMissingSsrcs];
    else
        [self processUpdates];
}

- (void)loadMore
{
    if (_isLoading || _nextOffset.length == 0)
        return;

    _isLoading = true;
    NSString *offset = _nextOffset;
    __weak TGGroupCallParticipantsContext *weakSelf = self;
    id<SDisposable> disposable = [[[TGGroupCallSignals participantsWithReference:_reference sources:@[] offset:offset limit:100] deliverOn:[SQueue mainQueue]] startWithNext:^(TGGroupCallParticipantsPage *page)
    {
        TGGroupCallParticipantsContext *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_isLoading = false;
            strongSelf->_nextOffset = page.nextOffset;
            strongSelf->_totalCount = MAX(strongSelf->_totalCount, page.totalCount);
            [strongSelf mergeParticipants:page.participants];
            [strongSelf notifyStateUpdated];
            [strongSelf continueAfterLoading];
        }
    } error:^(__unused id error)
    {
        TGGroupCallParticipantsContext *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_isLoading = false;
            [strongSelf continueAfterLoading];
        }
    } completed:nil];
    [_loadDisposable setDisposable:disposable];
}

- (void)ensureHaveParticipantsWithSsrcs:(NSArray *)ssrcs
{
    bool changed = false;
    for (NSNumber *ssrcValue in ssrcs)
    {
        uint32_t ssrc = (uint32_t)[ssrcValue unsignedIntValue];
        if (ssrc == 0)
            continue;

        bool found = false;
        for (TGGroupCallParticipant *participant in _participants)
        {
            if (participant.ssrc == ssrc)
            {
                found = true;
                break;
            }
            if (participant.presentation != nil && participant.presentation.audioSsrc == ssrc)
            {
                found = true;
                break;
            }
        }
        if (!found && ![_missingSsrcs containsObject:ssrcValue])
        {
            [_missingSsrcs addObject:ssrcValue];
            changed = true;
        }
    }
    if (changed)
        [self loadMissingSsrcs];
}

- (void)loadMissingSsrcs
{
    if (_isLoading || _missingSsrcs.count == 0)
        return;

    _isLoading = true;
    NSSet *missingSsrcs = [_missingSsrcs copy];
    __weak TGGroupCallParticipantsContext *weakSelf = self;
    id<SDisposable> disposable = [[[TGGroupCallSignals participantsWithReference:_reference sources:[missingSsrcs allObjects] offset:@"" limit:100] deliverOn:[SQueue mainQueue]] startWithNext:^(TGGroupCallParticipantsPage *page)
    {
        TGGroupCallParticipantsContext *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_isLoading = false;
            [strongSelf->_missingSsrcs minusSet:missingSsrcs];
            [strongSelf mergeParticipants:page.participants];
            strongSelf->_totalCount = MAX(strongSelf->_totalCount, MAX(page.totalCount, (int32_t)strongSelf->_participants.count));
            [strongSelf notifyStateUpdated];
            [strongSelf continueAfterLoading];
        }
    } error:^(__unused id error)
    {
        TGGroupCallParticipantsContext *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_isLoading = false;
            [strongSelf->_missingSsrcs minusSet:missingSsrcs];
            [strongSelf continueAfterLoading];
        }
    } completed:nil];
    [_loadDisposable setDisposable:disposable];
}

- (void)reportSpeakingPeerIds:(NSSet *)peerIds
{
    if (peerIds.count == 0)
        return;

    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    bool changed = false;
    for (NSUInteger index = 0; index < _participants.count; index++)
    {
        TGGroupCallParticipant *participant = _participants[index];
        if ([peerIds containsObject:@(participant.peerId)])
        {
            if (participant.activityTimestamp < now)
            {
                TGGroupCallParticipant *updated = [participant copy];
                updated.activityTimestamp = now;
                if (updated.activityRank <= -1)
                {
                    _nextActivityRank++;
                    updated.activityRank = _nextActivityRank;
                }
                [_participants setObject:updated atIndexedSubscript:index];
                changed = true;
            }
        }
    }
    if (changed)
    {
        [self sortParticipants];
        [self notifyStateUpdated];
    }
}

- (void)resetStaleActivityRanks
{
    NSTimeInterval cutoff = [[NSDate date] timeIntervalSince1970] - 60.0;
    bool changed = false;
    for (NSUInteger index = 0; index < _participants.count; index++)
    {
        TGGroupCallParticipant *participant = _participants[index];
        if (participant.activityRank >= 0 && participant.activityTimestamp < cutoff)
        {
            TGGroupCallParticipant *updated = [participant copy];
            updated.activityRank = -1;
            [_participants setObject:updated atIndexedSubscript:index];
            changed = true;
        }
    }
    if (changed)
    {
        [self sortParticipants];
        [self notifyStateUpdated];
    }
}

- (void)updateLocalParticipant:(TGGroupCallParticipant *)participant
{
    if (participant == nil)
        return;

    int index = [self indexOfPeerId:participant.peerId];
    if (index == (int)NSNotFound)
    {
        [_participants addObject:participant];
        _totalCount = MAX(_totalCount, (int32_t)_participants.count);
    }
    else
    {
        [_participants setObject:participant atIndexedSubscript:index];
    }
    [self sortParticipants];
    [self notifyStateUpdated];
}

- (void)removeParticipantWithPeerId:(int64_t)peerId
{
    int index = [self indexOfPeerId:peerId];
    if (index != (int)NSNotFound)
    {
        [_participants removeObjectAtIndex:index];
        _totalCount = MAX(0, _totalCount - 1);
        [self notifyStateUpdated];
    }
}

@end
