#import <Foundation/Foundation.h>

@class TGViewController;
@class UIView;

@interface TGInviteLinkActions : NSObject

+ (void)copyLink:(NSString *)link;
+ (void)shareLink:(NSString *)link fromController:(TGViewController *)controller sourceView:(UIView *)sourceView;

@end
