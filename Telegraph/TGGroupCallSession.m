#import "TGGroupCallSession.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>

#import "TGTelegramNetworking.h"
#import "TGTelegraph.h"
#import "TGDatabase.h"
#import "TL/TLMetaScheme.h"

#import "TGGroupCallAudioLevel.h"
#import "TGGroupCallContext.h"
#import "TGGroupCallFullInfo.h"
#import "TGGroupCallInfo.h"
#import "TGGroupCallJoinResult.h"
#import "TGGroupCallParticipant.h"
#import "TGGroupCallParticipantsContext.h"
#import "TGGroupCallParticipantsPage.h"
#import "TGGroupCallParticipantsState.h"
#import "TGGroupCallReference.h"
#import "TGGroupCallSessionState.h"
#import "TGGroupCallSignals.h"
#import "TGGroupCallStreamPart.h"
#import "TGGroupCallVideoChannelRequest.h"
#import "TGGroupCallVideoDescription.h"

#import "TGAudioSessionManager.h"

@interface TGChannelAdminRights (TGGroupCallAdminRights)
- (bool)canManageCalls;
@end

@implementation TGGroupCallSession
{
    NSString *_inviteHash;
    int64_t _myPeerId;
    TGGroupCallInfo *_info;
    TGGroupCallParticipantsContext *_participantsContext;
    TGGroupCallParticipantsState *_participantsState;
    TGGroupCallContext *_context;
    uint32_t _ssrc;
    int32_t _joinGeneration;
    int32_t _joinAttempts;
    int32_t _joinState;
    int32_t _networkState;
    int32_t _connectionMode;
    bool _isExternalStream;
    bool _isMuted;
    bool _canUnmute;
    bool _raisedHand;
    bool _canManageCall;
    bool _speakerEnabled;
    bool _wantsSpeaker;
    bool _started;
    bool _finished;
    NSMutableDictionary *_lastVoiceTimestamps;
    NSMutableDictionary *_lastLevelTimestamps;
    NSSet *_speakingPeerIds;
    NSMutableDictionary *_appliedVolumes;
    NSDictionary *_requestedVideoQualities;
    NSMutableDictionary *_videoViews;
    SVariable *_stateVariable;
    SPipe *_audioLevelsPipe;
    SMetaDisposable *_loadDisposable;
    SMetaDisposable *_joinDisposable;
    SMetaDisposable *_checkDisposable;
    SMetaDisposable *_currentTimeDisposable;
    SMetaDisposable *_editSelfDisposable;
    SMetaDisposable *_routeChangeDisposable;
    SDisposableSet *_actionsDisposable;
    NSMutableDictionary *_broadcastPartDisposables;
    STimer *_checkTimer;
    STimer *_speakingTimer;
    SMetaDisposable *_audioSessionDisposable;
}

+ (SQueue *)audioQueue
{
    static SQueue *queue = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        queue = [[SQueue alloc] init];
    });
    return queue;
}

+ (int32_t)currentAudioOutput
{
    if (iosMajorVersion() < 6)
    {
        UInt32 ioDataSize = sizeof(CFStringRef);
        CFStringRef outData = NULL;
        if (AudioSessionGetProperty(0x726F7574u, &ioDataSize, &outData) == 0 && outData != NULL)
        {
            int32_t result = 0;
            if (CFStringHasPrefix(outData, CFSTR("Speaker")))
                result = 1;
            else if (CFStringHasPrefix(outData, CFSTR("Receiver")))
                result = 2;
            CFRelease(outData);
            return result;
        }
        return 0;
    }

    AVAudioSession *audioSession = [AVAudioSession sharedInstance];
    for (AVAudioSessionPortDescription *port in audioSession.currentRoute.outputs)
    {
        if ([port.portType isEqualToString:AVAudioSessionPortBuiltInSpeaker])
            return 1;
        if ([port.portType isEqualToString:AVAudioSessionPortBuiltInReceiver])
            return 2;
    }
    return 0;
}

- (instancetype)initWithPeerId:(int64_t)peerId reference:(TGGroupCallReference *)reference joinAsPeerId:(int64_t)joinAsPeerId inviteHash:(NSString *)inviteHash
{
    self = [super init];
    if (self != nil)
    {
        _peerId = peerId;
        _reference = reference;
        _inviteHash = inviteHash;

        int64_t myPeerId = joinAsPeerId;
        if (myPeerId == 0)
            myPeerId = [TGTelegraphInstance clientUserId];
        _myPeerId = myPeerId;
        _joinAsPeerId = myPeerId;

        _isMuted = true;
        _canUnmute = true;
        _wantsSpeaker = true;
        _lastVoiceTimestamps = [[NSMutableDictionary alloc] init];
        _lastLevelTimestamps = [[NSMutableDictionary alloc] init];
        _speakingPeerIds = [NSSet set];
        _appliedVolumes = [[NSMutableDictionary alloc] init];
        _videoViews = [[NSMutableDictionary alloc] init];
        _broadcastPartDisposables = [[NSMutableDictionary alloc] init];
        _stateVariable = [[SVariable alloc] init];
        _audioLevelsPipe = [[SPipe alloc] init];
        _loadDisposable = [[SMetaDisposable alloc] init];
        _joinDisposable = [[SMetaDisposable alloc] init];
        _checkDisposable = [[SMetaDisposable alloc] init];
        _currentTimeDisposable = [[SMetaDisposable alloc] init];
        _editSelfDisposable = [[SMetaDisposable alloc] init];
        _routeChangeDisposable = [[SMetaDisposable alloc] init];
        _actionsDisposable = [[SDisposableSet alloc] init];

        _participantsContext = [[TGGroupCallParticipantsContext alloc] initWithReference:reference myPeerId:_myPeerId sortAscending:true];
        __weak TGGroupCallSession *weakSelf = self;
        _participantsContext.stateUpdated = ^(TGGroupCallParticipantsState *state)
        {
            TGGroupCallSession *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf participantsStateUpdated:state];
        };
        _participantsState = [_participantsContext state];
        _canManageCall = [self computeCanManageCall];
        [self updateState];
    }
    return self;
}

- (void)dealloc
{
    [_loadDisposable dispose];
    [_joinDisposable dispose];
    [_checkDisposable dispose];
    [_currentTimeDisposable dispose];
    [_editSelfDisposable dispose];
    [_routeChangeDisposable dispose];
    [_actionsDisposable dispose];
    for (SMetaDisposable *disposable in _broadcastPartDisposables.allValues)
        [disposable dispose];
    [_checkTimer invalidate];
    [_speakingTimer invalidate];
    [_context stop];
    [_audioSessionDisposable dispose];
}

- (SSignal *)state
{
    return [_stateVariable signal];
}

- (SSignal *)audioLevels
{
    return _audioLevelsPipe.signalProducer();
}

- (bool)computeCanManageCall
{
    if (_info.isCreator)
        return true;

    TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:_peerId];
    if (conversation == nil)
        return false;

    if (TGPeerIdIsChannel(_peerId))
    {
        if (conversation.channelRole != TGChannelRoleCreator)
            return [conversation.channelAdminRights canManageCalls];
        return true;
    }
    return conversation.isCreator || conversation.isAdmin;
}

- (void)updateState
{
    bool isBroadcast = false;
    if (_joinState == 2)
        isBroadcast = (_connectionMode == 1);

    _currentState = [[TGGroupCallSessionState alloc] initWithPeerId:_peerId info:_info myPeerId:_myPeerId networkState:_networkState joinState:_joinState isMuted:_isMuted canUnmute:_canUnmute raisedHand:_raisedHand canManageCall:_canManageCall isBroadcast:isBroadcast speakerEnabled:_speakerEnabled participants:_participantsState speakingPeerIds:_speakingPeerIds];
    [_stateVariable set:[SSignal single:_currentState]];
}

- (NSString *)errorTypeForError:(id)error
{
    if ([error isKindOfClass:[NSString class]])
        return error;
    return [[TGTelegramNetworking instance] extractNetworkErrorType:error];
}

- (void)start
{
    if (_started)
        return;

    _started = true;
    __weak TGGroupCallSession *weakSelf = self;
    id<SDisposable> disposable = [[[TGGroupCallSignals groupCallWithReference:_reference limit:100] deliverOn:[SQueue mainQueue]] startWithNext:^(TGGroupCallFullInfo *fullInfo)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf == nil || strongSelf->_finished)
            return;

        strongSelf->_info = fullInfo.info;
        strongSelf->_canManageCall = [strongSelf computeCanManageCall];
        [strongSelf->_participantsContext setSortAscending:strongSelf->_info.joinDateAscending];
        TGGroupCallParticipantsPage *participants = fullInfo.participants;
        [strongSelf->_participantsContext resetWithParticipants:participants.participants nextOffset:participants.nextOffset totalCount:participants.totalCount version:participants.version];
        if (strongSelf->_info.scheduleDate == 0)
            [strongSelf join];
        [strongSelf updateState];
    } error:^(id error)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        NSString *errorType = [strongSelf errorTypeForError:error];
        if ([errorType isEqualToString:@"GROUPCALL_DISCARDED"])
            [strongSelf finishWithReason:1 errorType:nil];
        else
            [strongSelf finishWithReason:2 errorType:errorType];
    } completed:nil];
    [_loadDisposable setDisposable:disposable];
    [self updateState];
}

- (void)join
{
    if (_finished || _joinState != 0)
        return;

    _joinState = 1;
    _networkState = 0;
    _joinGeneration++;
    [self acquireAudioSession];

    TGGroupCallContext *context = [[TGGroupCallContext alloc] init];
    _context = context;
    [_appliedVolumes removeAllObjects];
    [self attachContext:context generation:_joinGeneration];
    [context setIsMuted:_isMuted];

    bool muted = _isMuted;
    int32_t generation = _joinGeneration;
    __weak TGGroupCallSession *weakSelf = self;
    [context emitJoinPayload:^(NSString *payload, int32_t ssrc)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf == nil || strongSelf->_finished || strongSelf->_joinGeneration != generation)
            return;

        strongSelf->_ssrc = (uint32_t)ssrc;
        id<SDisposable> disposable = [[[TGGroupCallSignals joinGroupCallWithReference:strongSelf->_reference joinAsPeerId:strongSelf->_myPeerId muted:muted inviteHash:strongSelf->_inviteHash payload:payload] deliverOn:[SQueue mainQueue]] startWithNext:^(TGGroupCallJoinResult *result)
        {
            TGGroupCallSession *session = weakSelf;
            if (session != nil && session->_joinGeneration == generation)
                [session handleJoinResult:result];
        } error:^(id error)
        {
            TGGroupCallSession *session = weakSelf;
            if (session != nil && session->_joinGeneration == generation)
                [session handleJoinError:error];
        } completed:nil];
        [strongSelf->_joinDisposable setDisposable:disposable];
    }];
    [self updateState];
}

- (void)attachContext:(TGGroupCallContext *)context generation:(int32_t)generation
{
    __weak TGGroupCallSession *weakSelf = self;
    [context setNetworkStateChanged:^(bool isConnected, __unused bool isTransitioning)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        int32_t networkState = isConnected ? 1 : 0;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation && strongSelf->_networkState != networkState)
        {
            strongSelf->_networkState = networkState;
            [strongSelf updateState];
        }
    }];
    [context setAudioLevelsUpdated:^(NSArray *levels)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation)
            [strongSelf handleAudioLevels:levels];
    }];
    [context setBroadcastPartRequested:^(int64_t timestamp, int64_t duration)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation)
            [strongSelf requestBroadcastPartWithTimestamp:timestamp duration:duration];
    }];
    [context setCurrentTimeRequested:^
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation)
            [strongSelf requestCurrentTime];
    }];
    [context setRejoinNeeded:^
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation)
            [strongSelf rejoin];
    }];
}

- (void)handleJoinResult:(TGGroupCallJoinResult *)result
{
    if (_finished)
        return;

    _joinAttempts = 0;
    TGGroupCallInfo *resultInfo = result.info;
    if (resultInfo.isMin)
        _info = [resultInfo infoByMergingMinInfo:_info];
    else
        _info = resultInfo;

    _canManageCall = [self computeCanManageCall];
    _connectionMode = result.connectionMode;
    _isExternalStream = result.isExternalStream;
    _joinState = 2;

    if (result.connectionMode != 0)
    {
        [_context setConnectionMode:2 keepBroadcastConnectedIfWasEnabled:false];
    }
    else
    {
        [_context setConnectionMode:1 keepBroadcastConnectedIfWasEnabled:true];
        [_context setJoinResponsePayload:result.params];
    }

    if (_info.joinMuted && !_canManageCall && _isMuted)
        _canUnmute = false;

    if (!_info.isStream)
    {
        TGGroupCallParticipant *existing = [_participantsState participantWithPeerId:_myPeerId];
        int32_t joinDate = 0;
        if (existing != nil && existing.ssrc == _ssrc)
            joinDate = existing.joinDate;
        else
            joinDate = (int32_t)[[TGTelegramNetworking instance] globalTime];

        TGGroupCallParticipant *local = [TGGroupCallParticipant localParticipantWithPeerId:_myPeerId ssrc:_ssrc joinDate:joinDate muted:_isMuted canSelfUnmute:_canUnmute raiseHandRating:existing != nil ? existing.raiseHandRating : 0];
        if (existing != nil)
            [_participantsContext updateLocalParticipant:[local participantByMergingLocalStateFrom:existing]];
        else
            [_participantsContext updateLocalParticipant:local];
    }

    for (NSString *endpointId in _videoViews.allKeys)
        [_context setVideoView:_videoViews[endpointId] forEndpointId:endpointId];

    [self startTimers];
    [self updateVideoRequests];
    [self updateState];
}

- (void)handleJoinError:(id)error
{
    NSString *errorType = [self errorTypeForError:error];
    if ([errorType isEqualToString:@"GROUPCALL_SSRC_DUPLICATE_MUCH"] && _joinAttempts <= 2)
    {
        _joinAttempts++;
        [self stopContext];
        _joinState = 0;
        [self join];
    }
    else if ([errorType isEqualToString:@"GROUPCALL_INVALID"])
    {
        [self finishWithReason:1 errorType:nil];
    }
    else
    {
        [self finishWithReason:2 errorType:errorType];
    }
}

- (void)rejoin
{
    if (!_finished && _joinState == 2)
    {
        [self stopContext];
        _joinState = 0;
        [self join];
    }
}

- (void)rejoinAsPeerId:(int64_t)peerId
{
    if (_finished || peerId == 0 || _myPeerId == peerId)
        return;

    if (_joinState == 2)
    {
        id<SDisposable> disposable = [[TGGroupCallSignals leaveGroupCallWithReference:_reference source:_ssrc] startWithNext:nil];
        [_actionsDisposable add:disposable];
    }
    [_participantsContext removeParticipantWithPeerId:_myPeerId];
    _myPeerId = peerId;
    _joinAsPeerId = peerId;
    _isMuted = true;
    _canUnmute = true;
    _raisedHand = false;
    [_participantsContext setMyPeerId:peerId];
    [self stopContext];
    _joinState = 0;
    if (_info != nil && _info.scheduleDate == 0)
        [self join];
    [self updateState];
}

- (void)stopContext
{
    _joinGeneration++;
    [_joinDisposable setDisposable:nil];
    [_currentTimeDisposable setDisposable:nil];
    for (SMetaDisposable *disposable in _broadcastPartDisposables.allValues)
        [disposable dispose];
    [_broadcastPartDisposables removeAllObjects];
    [_checkTimer invalidate];
    _checkTimer = nil;
    [_context stop];
    _context = nil;
    _networkState = 0;
}

- (void)leave
{
    if (_finished)
        return;

    if (_joinState == 2)
    {
        id<SDisposable> disposable = [[TGGroupCallSignals leaveGroupCallWithReference:_reference source:_ssrc] startWithNext:nil];
        (void)disposable;
    }
    [self finishWithReason:0 errorType:nil];
}

- (void)endForAll
{
    if (_finished)
        return;

    id<SDisposable> disposable = [[TGGroupCallSignals discardGroupCallWithReference:_reference] startWithNext:nil];
    (void)disposable;
    [self finishWithReason:1 errorType:nil];
}

- (void)finishWithReason:(int32_t)reason errorType:(id)errorType
{
    if (_finished)
        return;

    _finished = true;
    [_loadDisposable dispose];
    [_editSelfDisposable dispose];
    [_routeChangeDisposable dispose];
    [_checkDisposable dispose];
    [self stopContext];
    [_speakingTimer invalidate];
    _speakingTimer = nil;
    [_audioSessionDisposable dispose];
    _audioSessionDisposable = nil;
    _joinState = 0;
    _speakingPeerIds = [NSSet set];
    [self updateState];
    if (_ended != nil)
        _ended(reason, errorType);
}

- (void)startTimers
{
    [_checkTimer invalidate];
    _checkTimer = nil;
    __weak TGGroupCallSession *weakSelf = self;
    if (_connectionMode == 0)
    {
        _checkTimer = [[STimer alloc] initWithTimeout:5.0 repeat:true completion:^
        {
            TGGroupCallSession *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf checkCall];
        } queue:[SQueue mainQueue]];
        [_checkTimer start];
    }
    if (_speakingTimer == nil)
    {
        _speakingTimer = [[STimer alloc] initWithTimeout:0.5 repeat:true completion:^
        {
            TGGroupCallSession *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf updateSpeakingPeersWithTimestamp:CFAbsoluteTimeGetCurrent()];
        } queue:[SQueue mainQueue]];
        [_speakingTimer start];
    }
}

- (void)checkCall
{
    if (_finished || _joinState != 2 || _ssrc == 0)
        return;

    int32_t generation = _joinGeneration;
    uint32_t ssrc = _ssrc;
    __weak TGGroupCallSession *weakSelf = self;
    id<SDisposable> disposable = [[[TGGroupCallSignals checkGroupCallWithReference:_reference sources:@[@(ssrc)]] deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *activeSsrcs)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation && strongSelf->_ssrc == ssrc)
        {
            if (![activeSsrcs containsObject:@(ssrc)])
                [strongSelf rejoin];
        }
    } error:^(id error)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation)
        {
            NSString *errorType = [strongSelf errorTypeForError:error];
            if ([errorType isEqualToString:@"GROUPCALL_JOIN_MISSING"])
                [strongSelf rejoin];
            else if ([errorType isEqualToString:@"GROUPCALL_INVALID"] || [errorType isEqualToString:@"GROUPCALL_FORBIDDEN"])
                [strongSelf finishWithReason:1 errorType:nil];
        }
    } completed:nil];
    [_checkDisposable setDisposable:disposable];
}

- (void)acquireAudioSession
{
    if (_audioSessionDisposable != nil)
        return;

    SMetaDisposable *audioSessionDisposable = [[SMetaDisposable alloc] init];
    _audioSessionDisposable = audioSessionDisposable;
    bool wantsSpeaker = _wantsSpeaker;
    __weak TGGroupCallSession *weakSelf = self;
    [[TGGroupCallSession audioQueue] dispatch:^
    {
        TGAudioSessionManager *manager = [TGAudioSessionManager instance];
        id<SDisposable> disposable = [manager requestSessionWithType:TGAudioSessionTypeCall interrupted:^{
        }];
        [audioSessionDisposable setDisposable:disposable];

        if (iosMajorVersion() < 6)
        {
            float bufferDuration = (float)[TGAudioSessionManager callPreferredIOBufferDuration];
            AudioSessionSetProperty(0x696F6264u, sizeof(bufferDuration), &bufferDuration);
        }
        else
        {
            [[AVAudioSession sharedInstance] setPreferredIOBufferDuration:[TGAudioSessionManager callPreferredIOBufferDuration] error:NULL];
        }
        [TGGroupCallSession applyWantsSpeaker:wantsSpeaker session:weakSelf];
    }];

    id<SDisposable> routeDisposable = [[[TGAudioSessionManager routeChange] deliverOn:[SQueue mainQueue]] startWithNext:^(__unused id next)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && !strongSelf->_finished)
        {
            bool wantsSpeaker = strongSelf->_wantsSpeaker;
            [[TGGroupCallSession audioQueue] dispatch:^
            {
                [TGGroupCallSession applyWantsSpeaker:wantsSpeaker session:weakSelf];
            }];
        }
    }];
    [_routeChangeDisposable setDisposable:routeDisposable];
}

+ (void)applyWantsSpeaker:(bool)wantsSpeaker session:(TGGroupCallSession *)session
{
    int32_t currentOutput = [self currentAudioOutput];
    if ((currentOutput == 0 && wantsSpeaker) || (currentOutput == 1 && !wantsSpeaker))
    {
        TGAudioRoute *route = currentOutput == 0 ? [TGAudioRoute routeForSpeaker] : [TGAudioRoute routeForBuiltIn:false];
        [[TGAudioSessionManager instance] applyRoute:route];
        currentOutput = [self currentAudioOutput];
    }
    bool speakerEnabled = currentOutput == 1;
    TGDispatchOnMainThread(^
    {
        if (session != nil && session->_speakerEnabled != speakerEnabled)
        {
            session->_speakerEnabled = speakerEnabled;
            [session updateState];
        }
    });
}

- (void)toggleSpeaker
{
    _wantsSpeaker = !_speakerEnabled;
    bool wantsSpeaker = _wantsSpeaker;
    __weak TGGroupCallSession *weakSelf = self;
    [[TGGroupCallSession audioQueue] dispatch:^
    {
        int32_t currentOutput = [TGGroupCallSession currentAudioOutput];
        if (currentOutput == 1)
        {
            if (!wantsSpeaker)
                [[TGAudioSessionManager instance] applyRoute:[TGAudioRoute routeForBuiltIn:false]];
        }
        else if (currentOutput == 2)
        {
            if (wantsSpeaker)
                [[TGAudioSessionManager instance] applyRoute:[TGAudioRoute routeForSpeaker]];
        }
        [TGGroupCallSession applyWantsSpeaker:wantsSpeaker session:weakSelf];
    }];
}

- (void)handleAudioLevels:(NSArray *)levels
{
    CFAbsoluteTime currentTime = CFAbsoluteTimeGetCurrent();
    NSMutableDictionary *levelsByPeerId = [[NSMutableDictionary alloc] init];
    NSMutableSet *missingSsrcs = nil;
    for (TGGroupCallAudioLevel *audioLevel in levels)
    {
        int64_t peerId = 0;
        if (audioLevel.ssrc == 0)
        {
            if (_isMuted)
                continue;
            peerId = _myPeerId;
        }
        else
        {
            TGGroupCallParticipant *participant = [_participantsState participantWithSsrc:audioLevel.ssrc];
            if (participant == nil)
            {
                if (missingSsrcs == nil)
                    missingSsrcs = [[NSMutableSet alloc] init];
                [missingSsrcs addObject:@(audioLevel.ssrc)];
                continue;
            }
            peerId = participant.peerId;
        }

        NSNumber *key = @(peerId);
        levelsByPeerId[key] = @(audioLevel.level);
        _lastLevelTimestamps[key] = @(currentTime);
        if (audioLevel.level > 0.1f && audioLevel.hasVoice)
            _lastVoiceTimestamps[key] = @(currentTime);
    }
    if (missingSsrcs.count != 0)
        [_participantsContext ensureHaveParticipantsWithSsrcs:missingSsrcs.allObjects];
    _audioLevelsPipe.sink(levelsByPeerId);
    [self updateSpeakingPeersWithTimestamp:currentTime];
}

- (void)updateSpeakingPeersWithTimestamp:(double)timestamp
{
    NSMutableSet *speakingPeerIds = [[NSMutableSet alloc] init];
    for (NSNumber *key in _lastVoiceTimestamps.allKeys)
    {
        NSTimeInterval voiceTimestamp = [_lastVoiceTimestamps[key] doubleValue];
        NSTimeInterval levelTimestamp = [_lastLevelTimestamps[key] doubleValue];
        bool muted = false;
        if (key.longLongValue == _myPeerId)
        {
            if (_isMuted)
                muted = true;
        }
        else
        {
            TGGroupCallParticipant *participant = [_participantsState participantWithPeerId:key.longLongValue];
            if (participant.isMutedState)
                muted = true;
        }
        if (!muted && timestamp - voiceTimestamp < 2.0 && timestamp - levelTimestamp < 3.0)
        {
            [speakingPeerIds addObject:key];
        }
        else
        {
            [_lastVoiceTimestamps removeObjectForKey:key];
            [_lastLevelTimestamps removeObjectForKey:key];
        }
    }

    if (![speakingPeerIds isEqualToSet:_speakingPeerIds])
    {
        _speakingPeerIds = speakingPeerIds;
        [_participantsContext reportSpeakingPeerIds:_speakingPeerIds];
        [self updateState];
    }
}

- (void)requestBroadcastPartWithTimestamp:(int64_t)timestamp duration:(int64_t)duration
{
    NSNumber *key = @(timestamp);
    if (_broadcastPartDisposables[key] != nil)
        return;

    int32_t datacenterId = _info.streamDcId;
    if (datacenterId == 0)
        datacenterId = (int32_t)[[TGTelegramNetworking instance] masterDatacenterId];
    int32_t generation = _joinGeneration;
    SMetaDisposable *disposable = [[SMetaDisposable alloc] init];
    _broadcastPartDisposables[key] = disposable;

    __weak TGGroupCallSession *weakSelf = self;
    id<SDisposable> signalDisposable = [[[TGGroupCallSignals streamPartWithReference:_reference datacenterId:datacenterId timestampMilliseconds:timestamp durationMilliseconds:duration] deliverOn:[SQueue mainQueue]] startWithNext:^(TGGroupCallStreamPart *part)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation)
        {
            [strongSelf->_broadcastPartDisposables removeObjectForKey:key];
            [strongSelf->_context handleBroadcastPartWithTimestamp:timestamp status:part.status data:part.data];
            if (part.status == 3)
                [strongSelf rejoin];
        }
    } error:^(__unused id error)
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_joinGeneration == generation)
        {
            [strongSelf->_broadcastPartDisposables removeObjectForKey:key];
            [strongSelf->_context handleBroadcastPartWithTimestamp:timestamp status:2 data:nil];
        }
    } completed:nil];
    [disposable setDisposable:signalDisposable];
}

- (void)requestCurrentTime
{
    if (_isExternalStream)
    {
        int32_t generation = _joinGeneration;
        __weak TGGroupCallSession *weakSelf = self;
        id<SDisposable> disposable = [[[TGGroupCallSignals streamChannelsWithReference:_reference] deliverOn:[SQueue mainQueue]] startWithNext:^(id next)
        {
            TGGroupCallSession *strongSelf = weakSelf;
            if (strongSelf == nil || strongSelf->_joinGeneration != generation)
                return;

            int64_t timestamp = 0;
            if ([next isKindOfClass:[TLphone_GroupCallStreamChannels class]])
            {
                for (id channel in ((TLphone_GroupCallStreamChannels *)next).channels)
                {
                    if ([channel isKindOfClass:[TLGroupCallStreamChannel class]])
                    {
                        int64_t lastTimestamp = ((TLGroupCallStreamChannel *)channel).last_timestamp_ms;
                        if (timestamp < lastTimestamp)
                            timestamp = lastTimestamp;
                    }
                }
            }
            if (timestamp != 0)
                [strongSelf->_context handleCurrentTime:timestamp];
            else
                [strongSelf scheduleCurrentTimeRetryWithGeneration:generation];
        } error:^(__unused id error)
        {
            TGGroupCallSession *strongSelf = weakSelf;
            if (strongSelf != nil && strongSelf->_joinGeneration == generation)
                [strongSelf scheduleCurrentTimeRetryWithGeneration:generation];
        } completed:nil];
        [_currentTimeDisposable setDisposable:disposable];
    }
    else
    {
        [_context handleCurrentTime:(int64_t)([[TGTelegramNetworking instance] globalTime] * 1000.0)];
    }
}

- (void)scheduleCurrentTimeRetryWithGeneration:(int32_t)generation
{
    __weak TGGroupCallSession *weakSelf = self;
    TGDispatchAfter(1.0, dispatch_get_main_queue(), ^
    {
        TGGroupCallSession *strongSelf = weakSelf;
        if (strongSelf != nil && !strongSelf->_finished && strongSelf->_joinGeneration == generation)
            [strongSelf requestCurrentTime];
    });
}

- (void)participantsStateUpdated:(TGGroupCallParticipantsState *)state
{
    _participantsState = state;
    [self applyVolumes];
    [self updateVideoRequests];
    [self updateState];
}

- (void)applyVolumes
{
    if (_context == nil)
        return;

    for (TGGroupCallParticipant *participant in _participantsState.participants)
    {
        if (participant.ssrc != 0 && participant.peerId != _myPeerId)
        {
            NSNumber *key = @(participant.ssrc);
            double effectiveVolume = participant.effectiveVolume;
            NSNumber *existing = _appliedVolumes[key];
            double difference = 0.0;
            if (existing != nil)
                difference = existing.doubleValue - effectiveVolume;
            else
                difference = effectiveVolume - 1.0;
            if (fabs(difference) >= 2.220446049250313e-16)
            {
                _appliedVolumes[key] = @(effectiveVolume);
                [_context setVolume:effectiveVolume forSsrc:participant.ssrc];
            }
        }
    }
}

- (void)applySelfParticipant:(TGGroupCallParticipant *)participant
{
    bool canUnmute = true;
    if (participant.muted)
    {
        canUnmute = participant.canSelfUnmute;
        if (!canUnmute && !_isMuted)
        {
            _isMuted = true;
            [_context setIsMuted:true];
        }
    }
    _canUnmute = canUnmute;
    _raisedHand = participant.hasRaisedHand;
}

- (void)handleParticipants:(NSArray *)participants version:(int32_t)version
{
    if (_finished)
        return;

    for (TGGroupCallParticipant *participant in participants)
    {
        if (participant.peerId == _myPeerId)
        {
            if (participant.left)
            {
                if (_joinState == 2 && participant.ssrc == _ssrc)
                {
                    [self finishWithReason:3 errorType:nil];
                    return;
                }
            }
            else if (_joinState != 0 && participant.ssrc == _ssrc)
            {
                [self applySelfParticipant:participant];
            }
        }
    }
    [_participantsContext addParticipantsUpdate:participants version:version];
    [self updateState];
}

- (void)handleGroupCallInfo:(TGGroupCallInfo *)info
{
    if (_finished || info.callId != _reference.callId)
        return;

    bool wasScheduled = _info != nil && _info.scheduleDate != 0;
    if (info.isMin)
        _info = [info infoByMergingMinInfo:_info];
    else
        _info = info;
    _canManageCall = [self computeCanManageCall];
    [_participantsContext setSortAscending:_info.joinDateAscending];
    [_participantsContext setTotalCount:_info.participantsCount];
    if (wasScheduled && _info.scheduleDate == 0 && _joinState == 0)
        [self join];
    [self updateState];
}

- (void)handleGroupCallDiscarded
{
    [self finishWithReason:1 errorType:nil];
}

- (void)loadMoreParticipants
{
    [_participantsContext loadMore];
}

- (void)setMuted:(bool)muted
{
    if (_finished || _isMuted == muted || (!muted && !_canUnmute))
        return;

    _isMuted = muted;
    [_context setIsMuted:muted];
    if (muted)
    {
        [_lastVoiceTimestamps removeObjectForKey:@(_myPeerId)];
        [self updateSpeakingPeersWithTimestamp:CFAbsoluteTimeGetCurrent()];
    }
    if (_joinState == 2)
    {
        TGGroupCallParticipant *participant = [_participantsState participantWithPeerId:_myPeerId];
        if (participant != nil)
            [_participantsContext updateLocalParticipant:[participant participantByUpdatingMuted:muted canSelfUnmute:true mutedByYou:false]];

        id<SDisposable> disposable = [[TGGroupCallSignals editParticipantWithReference:_reference peerId:_myPeerId muted:@(muted) volume:nil raiseHand:nil] startWithNext:nil];
        [_editSelfDisposable setDisposable:disposable];
    }
    [self updateState];
}

- (void)toggleMute
{
    [self setMuted:!_isMuted];
}

- (void)raiseHand
{
    if (_finished || _canUnmute || _raisedHand || _joinState != 2)
        return;

    _raisedHand = true;
    id<SDisposable> disposable = [[TGGroupCallSignals editParticipantWithReference:_reference peerId:_myPeerId muted:nil volume:nil raiseHand:@1] startWithNext:nil];
    [_actionsDisposable add:disposable];
    [self updateState];
}

- (void)lowerHand
{
    if (_finished || !_raisedHand || _joinState != 2)
        return;

    _raisedHand = false;
    TGGroupCallParticipant *participant = [_participantsState participantWithPeerId:_myPeerId];
    if (participant != nil)
        [_participantsContext updateLocalParticipant:[participant participantByUpdatingRaiseHandRating:0]];

    id<SDisposable> disposable = [[TGGroupCallSignals editParticipantWithReference:_reference peerId:_myPeerId muted:nil volume:nil raiseHand:@0] startWithNext:nil];
    [_actionsDisposable add:disposable];
    [self updateState];
}

- (void)setVolume:(int32_t)volume forPeerId:(int64_t)peerId
{
    TGGroupCallParticipant *participant = [_participantsState participantWithPeerId:peerId];
    if (participant != nil && peerId != _myPeerId)
    {
        [_participantsContext updateLocalParticipant:[participant participantByUpdatingVolume:volume]];
        id<SDisposable> disposable = [[TGGroupCallSignals editParticipantWithReference:_reference peerId:peerId muted:nil volume:@(volume) raiseHand:nil] startWithNext:nil];
        [_actionsDisposable add:disposable];
    }
}

- (void)setParticipantMuted:(bool)muted peerId:(int64_t)peerId
{
    TGGroupCallParticipant *participant = [_participantsState participantWithPeerId:peerId];
    if (participant != nil && peerId != _myPeerId)
    {
        TGGroupCallParticipant *updated = nil;
        if (_canManageCall)
            updated = [participant participantByUpdatingMuted:true canSelfUnmute:!muted mutedByYou:participant.mutedByYou];
        else
            updated = [participant participantByUpdatingMuted:participant.muted canSelfUnmute:participant.canSelfUnmute mutedByYou:muted];

        if (_canManageCall && !muted)
            updated = [updated participantByUpdatingRaiseHandRating:0];

        [_participantsContext updateLocalParticipant:updated];
        id<SDisposable> disposable = [[TGGroupCallSignals editParticipantWithReference:_reference peerId:peerId muted:@(muted) volume:nil raiseHand:nil] startWithNext:nil];
        [_actionsDisposable add:disposable];
    }
}

- (void)setJoinMuted:(bool)joinMuted
{
    if (_canManageCall)
    {
        id<SDisposable> disposable = [[TGGroupCallSignals toggleJoinMutedWithReference:_reference joinMuted:joinMuted] startWithNext:nil];
        [_actionsDisposable add:disposable];
    }
}

- (void)editTitle:(NSString *)title
{
    if (_canManageCall)
    {
        NSString *safeTitle = title != nil ? title : @"";
        id<SDisposable> disposable = [[TGGroupCallSignals editTitleWithReference:_reference title:safeTitle] startWithNext:nil];
        [_actionsDisposable add:disposable];
    }
}

- (void)toggleScheduledSubscription
{
    if (_info != nil && _info.scheduleDate != 0)
    {
        id<SDisposable> disposable = [[TGGroupCallSignals toggleStartSubscriptionWithReference:_reference subscribed:!_info.scheduleStartSubscribed] startWithNext:nil];
        [_actionsDisposable add:disposable];
    }
}

- (void)startScheduledCall
{
    if (_canManageCall && _info != nil && _info.scheduleDate != 0)
    {
        id<SDisposable> disposable = [[TGGroupCallSignals startScheduledGroupCallWithReference:_reference] startWithNext:nil];
        [_actionsDisposable add:disposable];
    }
}

- (void)inviteUserIds:(NSArray *)userIds
{
    if (userIds.count != 0)
    {
        id<SDisposable> disposable = [[TGGroupCallSignals inviteUserIds:userIds reference:_reference] startWithNext:nil];
        [_actionsDisposable add:disposable];
    }
}

- (void)setRequestedVideoEndpoints:(NSDictionary *)endpoints
{
    _requestedVideoQualities = endpoints;
    [self updateVideoRequests];
}

- (void)updateVideoRequests
{
    if (_context == nil || _joinState != 2 || _connectionMode != 0 || ![TGGroupCallContext supportsVideo])
        return;

    NSMutableArray *requests = [[NSMutableArray alloc] init];
    for (TGGroupCallParticipant *participant in _participantsState.participants)
    {
        if (participant.peerId == _myPeerId)
            continue;

        NSArray *videos = @[participant.video != nil ? participant.video : [NSNull null], participant.presentation != nil ? participant.presentation : [NSNull null]];
        for (id video in videos)
        {
            if ([video isKindOfClass:[TGGroupCallVideoDescription class]] && !((TGGroupCallVideoDescription *)video).isPaused)
            {
                TGGroupCallVideoDescription *videoDescription = (TGGroupCallVideoDescription *)video;
                if (videoDescription.endpointId.length != 0)
                {
                    NSNumber *maxQuality = _requestedVideoQualities[videoDescription.endpointId];
                    if (maxQuality != nil)
                    {
                        TGGroupCallVideoChannelRequest *request = [[TGGroupCallVideoChannelRequest alloc] initWithEndpointId:videoDescription.endpointId sourceGroups:videoDescription.sourceGroups minQuality:1 maxQuality:maxQuality.intValue];
                        [requests addObject:request];
                    }
                }
            }
        }
    }
    [_context setRequestedVideoChannels:requests];
}

- (void)setVideoView:(id)view forEndpointId:(NSString *)endpointId
{
    if (endpointId.length == 0)
        return;

    if (view != nil)
        _videoViews[endpointId] = view;
    else
        [_videoViews removeObjectForKey:endpointId];
    [_context setVideoView:view forEndpointId:endpointId];
}

@end
