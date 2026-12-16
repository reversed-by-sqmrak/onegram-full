#import "TGChatInviteAdmin.h"

@implementation TGChatInviteAdmin

- (instancetype)initWithAdminId:(int64_t)adminId invitesCount:(int32_t)invitesCount revokedInvitesCount:(int32_t)revokedInvitesCount
{
    self = [super init];
    if (self != nil)
    {
        _adminId = adminId;
        _invitesCount = invitesCount;
        _revokedInvitesCount = revokedInvitesCount;
    }
    return self;
}

@end
