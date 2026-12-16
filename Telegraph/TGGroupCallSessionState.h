#import <Foundation/Foundation.h>

@class TGGroupCallInfo;
@class TGGroupCallParticipantsState;

@interface TGGroupCallSessionState : NSObject

@property (nonatomic, readonly) int64_t peerId;
@property (nonatomic, strong, readonly) TGGroupCallInfo *info;
@property (nonatomic, readonly) int64_t myPeerId;
@property (nonatomic, readonly) int32_t networkState;
@property (nonatomic, readonly) bool isMuted;
@property (nonatomic, readonly) bool canUnmute;
@property (nonatomic, readonly) bool raisedHand;
@property (nonatomic, readonly) bool canManageCall;
@property (nonatomic, readonly) bool isBroadcast;
@property (nonatomic, readonly) bool speakerEnabled;
@property (nonatomic, readonly) int32_t joinState;
@property (nonatomic, readonly) bool isScheduled;
@property (nonatomic, strong, readonly) TGGroupCallParticipantsState *participants;
@property (nonatomic, strong, readonly) NSSet *speakingPeerIds;

- (instancetype)initWithPeerId:(int64_t)peerId info:(TGGroupCallInfo *)info myPeerId:(int64_t)myPeerId networkState:(int32_t)networkState joinState:(int32_t)joinState isMuted:(bool)isMuted canUnmute:(bool)canUnmute raisedHand:(bool)raisedHand canManageCall:(bool)canManageCall isBroadcast:(bool)isBroadcast speakerEnabled:(bool)speakerEnabled participants:(TGGroupCallParticipantsState *)participants speakingPeerIds:(NSSet *)speakingPeerIds;

@end
