#import "TGGroupCallSessionState.h"

#import "TGGroupCallInfo.h"
#import "TGGroupCallParticipantsState.h"

@interface TGGroupCallSessionState ()

@property (nonatomic) int64_t peerId;
@property (nonatomic, strong) TGGroupCallInfo *info;
@property (nonatomic) int64_t myPeerId;
@property (nonatomic) int32_t networkState;
@property (nonatomic) bool isMuted;
@property (nonatomic) bool canUnmute;
@property (nonatomic) bool raisedHand;
@property (nonatomic) bool canManageCall;
@property (nonatomic) bool isBroadcast;
@property (nonatomic) bool speakerEnabled;
@property (nonatomic) int32_t joinState;
@property (nonatomic, strong) TGGroupCallParticipantsState *participants;
@property (nonatomic, strong) NSSet *speakingPeerIds;

@end

@implementation TGGroupCallSessionState

- (instancetype)initWithPeerId:(int64_t)peerId info:(TGGroupCallInfo *)info myPeerId:(int64_t)myPeerId networkState:(int32_t)networkState joinState:(int32_t)joinState isMuted:(bool)isMuted canUnmute:(bool)canUnmute raisedHand:(bool)raisedHand canManageCall:(bool)canManageCall isBroadcast:(bool)isBroadcast speakerEnabled:(bool)speakerEnabled participants:(TGGroupCallParticipantsState *)participants speakingPeerIds:(NSSet *)speakingPeerIds
{
    self = [super init];
    if (self != nil)
    {
        _peerId = peerId;
        _info = info;
        _myPeerId = myPeerId;
        _networkState = networkState;
        _joinState = joinState;
        _isMuted = isMuted;
        _canUnmute = canUnmute;
        _raisedHand = raisedHand;
        _canManageCall = canManageCall;
        _isBroadcast = isBroadcast;
        _speakerEnabled = speakerEnabled;
        _participants = participants;
        _speakingPeerIds = speakingPeerIds != nil ? speakingPeerIds : [NSSet set];
    }
    return self;
}

- (bool)isScheduled
{
    return _info.scheduleDate != 0;
}

@end
