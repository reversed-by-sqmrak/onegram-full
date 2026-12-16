#import "OGProfileEditTopBar.h"

#if OG_PLUGINS_AVAILABLE

@implementation OGProfileEditTopBar

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGFloat nextX = 12.0f;
    for (UIView *view in self.subviews)
    {
        CGRect frame = view.frame;
        frame.origin.y = floorf((self.bounds.size.height - frame.size.height) * 0.5f);
        if (view.tag == 4)
            frame.origin.x = self.bounds.size.width - 12.0f - frame.size.width;
        else
        {
            frame.origin.x = nextX;
            nextX += frame.size.width + 8.0f;
        }
        view.frame = frame;
    }
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event
{
    UIView *view = [super hitTest:point withEvent:event];
    return view == self ? nil : view;
}

@end

#endif
