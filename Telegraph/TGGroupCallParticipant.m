#import "TGGroupCallParticipant.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TL/TLMetaScheme.h"
#import "TGGroupCallVideoDescription.h"

static int64_t TGGroupCallParticipantPeerIdForPeer(TLPeer *peer)
{
    if ([peer isKindOfClass:[TLPeer$peerUser class]])
        return TGPeerIdFromUserId(((TLPeer$peerUser *)peer).user_id);
    if ([peer isKindOfClass:[TLPeer$peerChat class]])
        return TGPeerIdFromGroupId(((TLPeer$peerChat *)peer).chat_id);
    if ([peer isKindOfClass:[TLPeer$peerChannel class]])
        return TGPeerIdFromChannelId(((TLPeer$peerChannel *)peer).channel_id);
    return 0;
}

@interface TGGroupCallParticipant ()

@property (nonatomic) int64_t peerId;
@property (nonatomic) uint32_t ssrc;
@property (nonatomic) int32_t joinDate;
@property (nonatomic) bool muted;
@property (nonatomic) bool canSelfUnmute;
@property (nonatomic) bool mutedByYou;
@property (nonatomic) int32_t volume;
@property (nonatomic) bool volumeByAdmin;
@property (nonatomic) bool isSelf;
@property (nonatomic) bool justJoined;
@property (nonatomic) bool left;
@property (nonatomic) bool versioned;
@property (nonatomic) bool isMin;
@property (nonatomic) bool videoJoined;
@property (nonatomic, strong) NSString *about;
@property (nonatomic) int64_t raiseHandRating;
@property (nonatomic, strong) TGGroupCallVideoDescription *video;
@property (nonatomic, strong) TGGroupCallVideoDescription *presentation;

@end

@implementation TGGroupCallParticipant

+ (TGGroupCallParticipant *)participantWithGroupCallParticipant:(TLGroupCallParticipant *)groupCallParticipant
{
    int64_t peerId = TGGroupCallParticipantPeerIdForPeer(groupCallParticipant.peer);
    if (peerId == 0)
        return nil;

    int32_t flags = groupCallParticipant.flags;
    TGGroupCallParticipant *participant = [[TGGroupCallParticipant alloc] init];
    participant.peerId = peerId;
    participant.ssrc = (uint32_t)groupCallParticipant.source;
    participant.joinDate = groupCallParticipant.date;
    participant.muted = (flags & 1) != 0;
    participant.left = (flags & 2) != 0;
    participant.canSelfUnmute = (flags & 4) != 0;
    participant.justJoined = (flags & 0x10) != 0;
    participant.versioned = (flags & 0x20) != 0;
    participant.isMin = (flags & 0x100) != 0;
    participant.mutedByYou = (flags & 0x200) != 0;
    participant.volumeByAdmin = (flags & 0x400) != 0;
    participant.isSelf = (flags & 0x1000) != 0;
    participant.videoJoined = (flags & 0x8000) != 0;
    participant.volume = (flags & 0x80) != 0 ? groupCallParticipant.volume : 10000;
    participant.about = (flags & 0x800) != 0 ? groupCallParticipant.about : nil;
    participant.raiseHandRating = (flags & 0x2000) != 0 ? groupCallParticipant.raise_hand_rating : 0;
    participant.video = (flags & 0x40) != 0 ? [TGGroupCallVideoDescription descriptionWithVideo:groupCallParticipant.video] : nil;
    participant.presentation = (flags & 0x4000) != 0 ? [TGGroupCallVideoDescription descriptionWithVideo:groupCallParticipant.presentation] : nil;
    participant.activityTimestamp = (flags & 8) != 0 ? (double)groupCallParticipant.active_date : 0.0;
    participant.activityRank = -1;
    return participant;
}

+ (TGGroupCallParticipant *)localParticipantWithPeerId:(int64_t)peerId ssrc:(uint32_t)ssrc joinDate:(int32_t)joinDate muted:(bool)muted canSelfUnmute:(bool)canSelfUnmute raiseHandRating:(int64_t)raiseHandRating
{
    TGGroupCallParticipant *participant = [[TGGroupCallParticipant alloc] init];
    participant.peerId = peerId;
    participant.ssrc = ssrc;
    participant.joinDate = joinDate;
    participant.muted = muted;
    participant.canSelfUnmute = canSelfUnmute;
    participant.isSelf = true;
    participant.volume = 10000;
    participant.raiseHandRating = raiseHandRating;
    participant.activityRank = -1;
    return participant;
}

- (id)copyWithZone:(NSZone *)zone
{
    TGGroupCallParticipant *participant = [[TGGroupCallParticipant alloc] init];
    participant.peerId = _peerId;
    participant.ssrc = _ssrc;
    participant.joinDate = _joinDate;
    participant.muted = _muted;
    participant.canSelfUnmute = _canSelfUnmute;
    participant.mutedByYou = _mutedByYou;
    participant.volume = _volume;
    participant.volumeByAdmin = _volumeByAdmin;
    participant.isSelf = _isSelf;
    participant.justJoined = _justJoined;
    participant.left = _left;
    participant.versioned = _versioned;
    participant.isMin = _isMin;
    participant.videoJoined = _videoJoined;
    participant.about = _about;
    participant.raiseHandRating = _raiseHandRating;
    participant.video = _video;
    participant.presentation = _presentation;
    participant.activityTimestamp = _activityTimestamp;
    participant.activityRank = _activityRank;
    return participant;
}

- (bool)hasRaisedHand
{
    return _raiseHandRating != 0;
}

- (bool)isMutedByAdmin
{
    return _muted && !_canSelfUnmute;
}

- (bool)isMutedState
{
    return _muted || _mutedByYou;
}

- (double)effectiveVolume
{
    if (_mutedByYou)
        return 0.0;
    return (double)_volume / 10000.0;
}

- (TGGroupCallParticipant *)participantByUpdatingMuted:(bool)muted canSelfUnmute:(bool)canSelfUnmute mutedByYou:(bool)mutedByYou
{
    TGGroupCallParticipant *participant = [self copy];
    participant.muted = muted;
    participant.canSelfUnmute = canSelfUnmute;
    participant.mutedByYou = mutedByYou;
    return participant;
}

- (TGGroupCallParticipant *)participantByUpdatingVolume:(int32_t)volume
{
    TGGroupCallParticipant *participant = [self copy];
    participant.volume = volume;
    return participant;
}

- (TGGroupCallParticipant *)participantByUpdatingRaiseHandRating:(int64_t)raiseHandRating
{
    TGGroupCallParticipant *participant = [self copy];
    participant.raiseHandRating = raiseHandRating;
    return participant;
}

- (TGGroupCallParticipant *)participantByMergingLocalStateFrom:(TGGroupCallParticipant *)participant
{
    if (participant == nil)
        return self;

    TGGroupCallParticipant *merged = [self copy];
    if (participant.joinDate != 0)
        merged.joinDate = participant.joinDate;
    if (participant.activityTimestamp > merged.activityTimestamp)
        merged.activityTimestamp = participant.activityTimestamp;
    merged.activityRank = participant.activityRank;
    if (self.isMin)
    {
        if (participant.mutedByYou)
        {
            merged.muted = participant.muted;
            merged.canSelfUnmute = participant.canSelfUnmute;
            merged.mutedByYou = participant.mutedByYou;
        }
        merged.volume = participant.volume;
    }
    if (merged.isMutedByAdmin)
    {
        merged.activityRank = -1;
        merged.activityTimestamp = 0.0;
    }
    return merged;
}

@end
