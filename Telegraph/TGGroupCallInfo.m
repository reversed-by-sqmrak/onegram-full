#import "TGGroupCallInfo.h"

#import "TL/TLMetaScheme.h"
#import "TGGroupCallReference.h"

@interface TGGroupCallInfo ()

@property (nonatomic) int64_t callId;
@property (nonatomic) int64_t accessHash;
@property (nonatomic) int32_t participantsCount;
@property (nonatomic, strong) NSString *title;
@property (nonatomic) int32_t streamDcId;
@property (nonatomic) int32_t recordStartDate;
@property (nonatomic) int32_t scheduleDate;
@property (nonatomic) int32_t unmutedVideoCount;
@property (nonatomic) int32_t unmutedVideoLimit;
@property (nonatomic) int32_t version;
@property (nonatomic, strong) NSString *inviteLink;
@property (nonatomic) bool joinMuted;
@property (nonatomic) bool canChangeJoinMuted;
@property (nonatomic) bool joinDateAscending;
@property (nonatomic) bool scheduleStartSubscribed;
@property (nonatomic) bool canStartVideo;
@property (nonatomic) bool recordVideoActive;
@property (nonatomic) bool isStream;
@property (nonatomic) bool listenersHidden;
@property (nonatomic) bool isCreator;
@property (nonatomic) bool isMin;

@end

@implementation TGGroupCallInfo

+ (TGGroupCallInfo *)infoWithGroupCall:(TLGroupCall *)groupCall
{
    if (![groupCall isKindOfClass:[TLGroupCall$groupCall class]])
        return nil;

    TLGroupCall$groupCall *concreteGroupCall = (TLGroupCall$groupCall *)groupCall;
    int32_t flags = concreteGroupCall.flags;
    TGGroupCallInfo *info = [[TGGroupCallInfo alloc] init];
    info.callId = concreteGroupCall.n_id;
    info.accessHash = concreteGroupCall.access_hash;
    info.participantsCount = concreteGroupCall.participants_count;
    info.title = (flags & 8) != 0 ? concreteGroupCall.title : nil;
    info.streamDcId = (flags & 0x10) != 0 ? concreteGroupCall.stream_dc_id : 0;
    info.recordStartDate = (flags & 0x20) != 0 ? concreteGroupCall.record_start_date : 0;
    info.scheduleDate = (flags & 0x80) != 0 ? concreteGroupCall.schedule_date : 0;
    info.unmutedVideoCount = (flags & 0x400) != 0 ? concreteGroupCall.unmuted_video_count : 0;
    info.unmutedVideoLimit = concreteGroupCall.unmuted_video_limit;
    info.version = concreteGroupCall.version;
    info.inviteLink = (flags & 0x10000) != 0 ? concreteGroupCall.invite_link : nil;
    info.joinMuted = (flags & 2) != 0;
    info.canChangeJoinMuted = (flags & 4) != 0;
    info.joinDateAscending = (flags & 0x40) != 0;
    info.scheduleStartSubscribed = (flags & 0x100) != 0;
    info.canStartVideo = (flags & 0x200) != 0;
    info.recordVideoActive = (flags & 0x800) != 0;
    info.isStream = (flags & 0x1000) != 0;
    info.listenersHidden = (flags & 0x2000) != 0;
    info.isCreator = (flags & 0x8000) != 0;
    info.isMin = (flags & 0x80000) != 0;
    return info;
}

- (TGGroupCallReference *)reference
{
    return [[TGGroupCallReference alloc] initWithCallId:_callId accessHash:_accessHash];
}

- (TGGroupCallInfo *)infoByMergingMinInfo:(TGGroupCallInfo *)minInfo
{
    if (!_isMin || minInfo == nil)
        return self;

    TGGroupCallInfo *info = [[TGGroupCallInfo alloc] init];
    info.callId = _callId;
    info.accessHash = _accessHash;
    info.participantsCount = _participantsCount;
    info.title = _title;
    info.streamDcId = _streamDcId != 0 ? _streamDcId : minInfo.streamDcId;
    info.recordStartDate = _recordStartDate;
    info.scheduleDate = _scheduleDate;
    info.unmutedVideoCount = _unmutedVideoCount;
    info.unmutedVideoLimit = _unmutedVideoLimit;
    info.version = _version;
    info.inviteLink = _inviteLink != nil ? _inviteLink : minInfo.inviteLink;
    info.joinMuted = _joinMuted;
    info.canChangeJoinMuted = minInfo.canChangeJoinMuted;
    info.joinDateAscending = _joinDateAscending;
    info.scheduleStartSubscribed = minInfo.scheduleStartSubscribed;
    info.canStartVideo = minInfo.canStartVideo;
    info.recordVideoActive = _recordVideoActive;
    info.isStream = _isStream;
    info.listenersHidden = _listenersHidden;
    info.isCreator = minInfo.isCreator;
    info.isMin = false;
    return info;
}

@end
