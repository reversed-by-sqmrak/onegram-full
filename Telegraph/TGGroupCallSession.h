#import <Foundation/Foundation.h>

#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"

@class TGGroupCallContext;
@class TGGroupCallInfo;
@class TGGroupCallJoinResult;
@class TGGroupCallParticipant;
@class TGGroupCallParticipantsState;
@class TGGroupCallReference;
@class TGGroupCallSessionState;
@class SQueue;

@interface TGGroupCallSession : NSObject

@property (nonatomic, readonly) int64_t peerId;
@property (nonatomic, strong, readonly) TGGroupCallReference *reference;
@property (nonatomic, readonly) int64_t joinAsPeerId;
@property (nonatomic, strong, readonly) TGGroupCallSessionState *currentState;
@property (nonatomic, copy) void (^ended)(int reason, id error);

+ (SQueue *)audioQueue;
+ (int32_t)currentAudioOutput;
+ (void)applyWantsSpeaker:(bool)wantsSpeaker session:(TGGroupCallSession *)session;

- (instancetype)initWithPeerId:(int64_t)peerId reference:(TGGroupCallReference *)reference joinAsPeerId:(int64_t)joinAsPeerId inviteHash:(NSString *)inviteHash;
- (SSignal *)state;
- (SSignal *)audioLevels;
- (bool)computeCanManageCall;
- (void)updateState;
- (NSString *)errorTypeForError:(id)error;
- (void)start;
- (void)join;
- (void)attachContext:(TGGroupCallContext *)context generation:(int32_t)generation;
- (void)handleJoinResult:(TGGroupCallJoinResult *)result;
- (void)handleJoinError:(id)error;
- (void)rejoin;
- (void)rejoinAsPeerId:(int64_t)peerId;
- (void)stopContext;
- (void)leave;
- (void)endForAll;
- (void)finishWithReason:(int32_t)reason errorType:(id)errorType;
- (void)startTimers;
- (void)checkCall;
- (void)acquireAudioSession;
- (void)toggleSpeaker;
- (void)handleAudioLevels:(NSArray *)levels;
- (void)updateSpeakingPeersWithTimestamp:(double)timestamp;
- (void)requestBroadcastPartWithTimestamp:(int64_t)timestamp duration:(int64_t)duration;
- (void)requestCurrentTime;
- (void)scheduleCurrentTimeRetryWithGeneration:(int32_t)generation;
- (void)participantsStateUpdated:(TGGroupCallParticipantsState *)state;
- (void)applyVolumes;
- (void)applySelfParticipant:(TGGroupCallParticipant *)participant;
- (void)handleParticipants:(NSArray *)participants version:(int32_t)version;
- (void)handleGroupCallInfo:(TGGroupCallInfo *)info;
- (void)handleGroupCallDiscarded;
- (void)loadMoreParticipants;
- (void)setMuted:(bool)muted;
- (void)toggleMute;
- (void)raiseHand;
- (void)lowerHand;
- (void)setVolume:(int32_t)volume forPeerId:(int64_t)peerId;
- (void)setParticipantMuted:(bool)muted peerId:(int64_t)peerId;
- (void)setJoinMuted:(bool)joinMuted;
- (void)editTitle:(NSString *)title;
- (void)toggleScheduledSubscription;
- (void)startScheduledCall;
- (void)inviteUserIds:(NSArray *)userIds;
- (void)setRequestedVideoEndpoints:(NSDictionary *)endpoints;
- (void)updateVideoRequests;
- (void)setVideoView:(id)view forEndpointId:(NSString *)endpointId;

@end
