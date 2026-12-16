#import <Foundation/Foundation.h>

@class TGChatInviteLink;

@interface TGChatInviteLinkRevocation : NSObject

@property (nonatomic, strong, readonly) TGChatInviteLink *revokedLink;
@property (nonatomic, strong, readonly) TGChatInviteLink *replacementLink;

- (instancetype)initWithRevokedLink:(TGChatInviteLink *)revokedLink replacementLink:(TGChatInviteLink *)replacementLink;

@end
