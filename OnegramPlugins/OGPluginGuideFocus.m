#import "OGPluginGuideFocus.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#include <math.h>

static UIView *OGPluginGuideOverlay = nil;

@implementation OGPluginGuideFocus

+ (UIView *)matchIdentifier:(NSString *)identifier inView:(UIView *)view
{
    if (view == nil || view.hidden || view.alpha < 0.05f)
        return nil;
    if ([NSStringFromClass([view class]) isEqualToString:@"OGOnegramSDKSheetOverlay"])
        return nil;
    if ([view respondsToSelector:@selector(accessibilityIdentifier)] && [[view accessibilityIdentifier] isEqualToString:identifier])
        return view;
    if ([view isKindOfClass:[UILabel class]] && [[(UILabel *)view text] isEqualToString:identifier])
        return view;
    if ([view isKindOfClass:[UIButton class]] && [[(UIButton *)view titleForState:UIControlStateNormal] isEqualToString:identifier])
        return view;
    for (UIView *subview in view.subviews.reverseObjectEnumerator)
    {
        UIView *match = [self matchIdentifier:identifier inView:subview];
        if (match != nil)
            return match;
    }
    return nil;
}

+ (NSDictionary *)rectForIdentifier:(NSString *)identifier
{
    if (![NSThread isMainThread] || ![identifier isKindOfClass:[NSString class]] || identifier.length == 0 || identifier.length > 128)
        return nil;
    UIWindow *window = [UIApplication sharedApplication].keyWindow;
    if (window == nil)
        return nil;
    for (UIView *subview in window.subviews.reverseObjectEnumerator)
    {
        if (subview == OGPluginGuideOverlay)
            continue;
        UIView *match = [self matchIdentifier:identifier inView:subview];
        if (match == nil)
            continue;
        if (match.window != window)
            return nil;
        CGRect frame = [match convertRect:match.bounds toView:window];
        CGRect visible = CGRectIntersection(frame, window.bounds);
        if (CGRectIsNull(visible) || CGRectIsEmpty(visible))
            return nil;
        return @{
            @"x": @(visible.origin.x),
            @"y": @(visible.origin.y),
            @"width": @(visible.size.width),
            @"height": @(visible.size.height)
        };
    }
    return nil;
}

+ (BOOL)highlightIdentifier:(NSString *)identifier
{
    if (![NSThread isMainThread])
        return false;
    NSDictionary *frame = [self rectForIdentifier:identifier];
    [self clear];
    if (frame == nil)
        return false;
    UIWindow *window = [UIApplication sharedApplication].keyWindow;
    UIView *overlay = [[UIView alloc] initWithFrame:window != nil ? window.bounds : CGRectZero];
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    overlay.userInteractionEnabled = false;
    overlay.backgroundColor = [UIColor clearColor];
    CGRect rect = CGRectMake([frame[@"x"] floatValue], [frame[@"y"] floatValue], [frame[@"width"] floatValue], [frame[@"height"] floatValue]);
    rect = CGRectInset(rect, -5.0f, -5.0f);
    UIBezierPath *path = [UIBezierPath bezierPathWithRect:overlay.bounds];
    [path appendPath:[UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:12.0f]];
    CAShapeLayer *mask = [CAShapeLayer layer];
    mask.frame = overlay.bounds;
    mask.path = path.CGPath;
    mask.fillRule = kCAFillRuleEvenOdd;
    mask.fillColor = [UIColor colorWithWhite:0.0f alpha:0.48f].CGColor;
    [overlay.layer addSublayer:mask];
    CAShapeLayer *outline = [CAShapeLayer layer];
    outline.path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:12.0f].CGPath;
    outline.fillColor = [UIColor clearColor].CGColor;
    outline.strokeColor = [UIColor colorWithRed:1.0f green:0.8f blue:0.3f alpha:1.0f].CGColor;
    outline.lineWidth = 3.0f;
    [overlay.layer addSublayer:outline];
    CABasicAnimation *pulse = [CABasicAnimation animationWithKeyPath:@"opacity"];
    pulse.fromValue = @(0.45f);
    pulse.toValue = @(1.0f);
    pulse.duration = 0.8;
    pulse.autoreverses = true;
    pulse.repeatCount = HUGE_VALF;
    [outline addAnimation:pulse forKey:@"guidePulse"];
    [window addSubview:overlay];
    OGPluginGuideOverlay = overlay;
    return true;
}

+ (void)clear
{
    if (![NSThread isMainThread])
        return;
    [OGPluginGuideOverlay removeFromSuperview];
    OGPluginGuideOverlay = nil;
}

@end

#endif
