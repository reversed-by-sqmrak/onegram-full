#import "TGChatInviteLinkRevocation.h"

#import "TGChatInviteLink.h"

@implementation TGChatInviteLinkRevocation

- (instancetype)initWithRevokedLink:(TGChatInviteLink *)revokedLink replacementLink:(TGChatInviteLink *)replacementLink
{
    self = [super init];
    if (self != nil)
    {
        _revokedLink = revokedLink;
        _replacementLink = replacementLink;
    }
    return self;
}

@end
