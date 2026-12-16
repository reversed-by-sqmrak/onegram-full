#import <Foundation/Foundation.h>

@class TLExportedChatInvite;

@interface TGChatInviteLink : NSObject

@property (nonatomic, strong, readonly) NSString *link;
@property (nonatomic, strong, readonly) NSString *title;
@property (nonatomic, readonly) int64_t adminId;
@property (nonatomic, readonly) int32_t date;
@property (nonatomic, readonly) int32_t startDate;
@property (nonatomic, readonly) int32_t expireDate;
@property (nonatomic, readonly) int32_t usageLimit;
@property (nonatomic, readonly) int32_t usage;
@property (nonatomic, readonly) int32_t requested;
@property (nonatomic, readonly) int32_t subscriptionExpired;
@property (nonatomic, readonly) bool revoked;
@property (nonatomic, readonly) bool permanent;
@property (nonatomic, readonly) bool requestNeeded;
@property (nonatomic, readonly) int32_t subscriptionPeriod;
@property (nonatomic, readonly) int64_t subscriptionAmount;

- (instancetype)initWithTL:(TLExportedChatInvite *)invite;

- (bool)isExpiredAtTime:(int32_t)time;
- (bool)isExhausted;
- (bool)isActiveAtTime:(int32_t)time;
- (NSString *)displayTitle;

@end
