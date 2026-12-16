#import "OGSDKChatTagTarget.h"

#if OG_PLUGINS_AVAILABLE

#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

@interface OGPluginUIBridge (OGSDKValidation)
+ (BOOL)validateDialogCell:(UIView *)cell generation:(NSNumber *)generation;
+ (BOOL)validateMessageCell:(UIView *)cell controller:(UIViewController *)controller generation:(NSNumber *)generation messageId:(int)messageId;
@end

@implementation OGSDKChatTagTarget

- (void)pressed:(id)sender
{
    UIView *cell = [self cell];
    if (cell == nil)
        return;
    BOOL valid;
    if ([self dialog])
        valid = [OGPluginUIBridge validateDialogCell:cell generation:[self generation]];
    else
        valid = [OGPluginUIBridge validateMessageCell:cell controller:[self controller] generation:[self generation] messageId:[self messageId]];
    if (valid)
        OGPluginUIChatTagPressed([self tag]);
}

@end

#endif
