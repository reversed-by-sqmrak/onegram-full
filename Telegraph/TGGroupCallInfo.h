#import <Foundation/Foundation.h>

@class TGGroupCallReference;
@class TLGroupCall;

@interface TGGroupCallInfo : NSObject

@property (nonatomic, readonly) int64_t callId;
@property (nonatomic, readonly) int64_t accessHash;
@property (nonatomic, readonly) int32_t participantsCount;
@property (nonatomic, strong, readonly) NSString *title;
@property (nonatomic, readonly) int32_t streamDcId;
@property (nonatomic, readonly) int32_t recordStartDate;
@property (nonatomic, readonly) int32_t scheduleDate;
@property (nonatomic, readonly) int32_t unmutedVideoCount;
@property (nonatomic, readonly) int32_t unmutedVideoLimit;
@property (nonatomic, readonly) int32_t version;
@property (nonatomic, strong, readonly) NSString *inviteLink;
@property (nonatomic, readonly) bool joinMuted;
@property (nonatomic, readonly) bool canChangeJoinMuted;
@property (nonatomic, readonly) bool joinDateAscending;
@property (nonatomic, readonly) bool scheduleStartSubscribed;
@property (nonatomic, readonly) bool canStartVideo;
@property (nonatomic, readonly) bool recordVideoActive;
@property (nonatomic, readonly) bool isStream;
@property (nonatomic, readonly) bool listenersHidden;
@property (nonatomic, readonly) bool isCreator;
@property (nonatomic, readonly) bool isMin;

+ (TGGroupCallInfo *)infoWithGroupCall:(TLGroupCall *)groupCall;

- (TGGroupCallReference *)reference;
- (TGGroupCallInfo *)infoByMergingMinInfo:(TGGroupCallInfo *)minInfo;

@end
