#import "TGVoiceChatTableView.h"

@implementation TGVoiceChatTableView

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event
{
    if (point.y < 0.0f)
        return nil;
    return [super hitTest:point withEvent:event];
}

@end
