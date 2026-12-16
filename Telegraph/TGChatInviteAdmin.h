#import <Foundation/Foundation.h>

@interface TGChatInviteAdmin : NSObject

@property (nonatomic, readonly) int64_t adminId;
@property (nonatomic, readonly) int32_t invitesCount;
@property (nonatomic, readonly) int32_t revokedInvitesCount;

- (instancetype)initWithAdminId:(int64_t)adminId invitesCount:(int32_t)invitesCount revokedInvitesCount:(int32_t)revokedInvitesCount;

@end
