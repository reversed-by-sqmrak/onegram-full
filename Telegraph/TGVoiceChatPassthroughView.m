#import "TGVoiceChatPassthroughView.h"

@implementation TGVoiceChatPassthroughView

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event
{
    UIView *result = [super hitTest:point withEvent:event];
    if (result == self)
        result = nil;
    return result;
}

@end
