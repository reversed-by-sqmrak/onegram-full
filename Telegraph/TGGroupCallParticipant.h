#import <Foundation/Foundation.h>

@class TGGroupCallVideoDescription;
@class TLGroupCallParticipant;

@interface TGGroupCallParticipant : NSObject

@property (nonatomic, readonly) int64_t peerId;
@property (nonatomic, readonly) uint32_t ssrc;
@property (nonatomic, readonly) int32_t joinDate;
@property (nonatomic, readonly) bool muted;
@property (nonatomic, readonly) bool canSelfUnmute;
@property (nonatomic, readonly) bool mutedByYou;
@property (nonatomic, readonly) int32_t volume;
@property (nonatomic, readonly) bool volumeByAdmin;
@property (nonatomic, readonly) bool isSelf;
@property (nonatomic, readonly) bool justJoined;
@property (nonatomic, readonly) bool left;
@property (nonatomic, readonly) bool versioned;
@property (nonatomic, readonly) bool isMin;
@property (nonatomic, readonly) bool videoJoined;
@property (nonatomic, strong, readonly) NSString *about;
@property (nonatomic, readonly) int64_t raiseHandRating;
@property (nonatomic, strong, readonly) TGGroupCallVideoDescription *video;
@property (nonatomic, strong, readonly) TGGroupCallVideoDescription *presentation;
@property (nonatomic) double activityTimestamp;
@property (nonatomic) int32_t activityRank;

+ (TGGroupCallParticipant *)participantWithGroupCallParticipant:(TLGroupCallParticipant *)groupCallParticipant;
+ (TGGroupCallParticipant *)localParticipantWithPeerId:(int64_t)peerId ssrc:(uint32_t)ssrc joinDate:(int32_t)joinDate muted:(bool)muted canSelfUnmute:(bool)canSelfUnmute raiseHandRating:(int64_t)raiseHandRating;

- (id)copyWithZone:(NSZone *)zone;
- (bool)hasRaisedHand;
- (bool)isMutedByAdmin;
- (bool)isMutedState;
- (double)effectiveVolume;
- (TGGroupCallParticipant *)participantByUpdatingMuted:(bool)muted canSelfUnmute:(bool)canSelfUnmute mutedByYou:(bool)mutedByYou;
- (TGGroupCallParticipant *)participantByUpdatingVolume:(int32_t)volume;
- (TGGroupCallParticipant *)participantByUpdatingRaiseHandRating:(int64_t)raiseHandRating;
- (TGGroupCallParticipant *)participantByMergingLocalStateFrom:(TGGroupCallParticipant *)participant;

@end
