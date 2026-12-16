#import "TGVoiceChatSideButton.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

@interface TGVoiceChatSideButton () {
    CAShapeLayer *_circleLayer;
    UIImageView *_iconView;
    UILabel *_textLabel;
    int _icon;
    bool _hasIcon;
}

@end

@implementation TGVoiceChatSideButton

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        _circleLayer = [[CAShapeLayer alloc] init];
        CGMutablePathRef path = CGPathCreateMutable();
        CGPathAddEllipseInRect(path, NULL, CGRectMake(0.0f, 0.0f, 56.0f, 56.0f));
        _circleLayer.path = path;
        CGPathRelease(path);
        _circleLayer.fillColor = [UIColor colorWithRed:0.172549f green:0.172549f blue:0.180392f alpha:1.0f].CGColor;
        [self.layer addSublayer:_circleLayer];

        _iconView = [[UIImageView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 56.0f, 56.0f)];
        [self addSubview:_iconView];

        _textLabel = [[UILabel alloc] init];
        _textLabel.backgroundColor = [UIColor clearColor];
        _textLabel.textColor = [UIColor whiteColor];
        _textLabel.font = TGSystemFontOfSize(13.0f);
        _textLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_textLabel];
    }
    return self;
}

- (void)setFillColor:(UIColor *)fillColor icon:(int)icon text:(NSString *)text animated:(bool)animated
{
    CGColorRef previousColor = _circleLayer.fillColor;
    if (previousColor != NULL && animated && !CGColorEqualToColor(previousColor, fillColor.CGColor))
    {
        CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"fillColor"];
        animation.fromValue = (__bridge id)previousColor;
        animation.toValue = (__bridge id)fillColor.CGColor;
        animation.duration = 0.3;
        [_circleLayer addAnimation:animation forKey:@"fillColor"];
    }

    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _circleLayer.fillColor = fillColor.CGColor;
    [CATransaction commit];

    if (!_hasIcon || _icon != icon)
    {
        _hasIcon = true;
        _icon = icon;

        UIGraphicsBeginImageContextWithOptions(CGSizeMake(56.0f, 56.0f), false, 0.0f);
        CGContextRef context = UIGraphicsGetCurrentContext();
        CGContextSetStrokeColorWithColor(context, [UIColor whiteColor].CGColor);
        CGContextSetFillColorWithColor(context, [UIColor whiteColor].CGColor);
        CGContextSetLineCap(context, kCGLineCapRound);
        CGContextSetLineJoin(context, kCGLineJoinRound);

        switch (icon)
        {
            case 0:
                CGContextBeginPath(context);
                CGContextMoveToPoint(context, 15.0f, 23.5f);
                CGContextAddLineToPoint(context, 20.5f, 23.5f);
                CGContextAddLineToPoint(context, 27.0f, 17.5f);
                CGContextAddLineToPoint(context, 27.0f, 38.5f);
                CGContextAddLineToPoint(context, 20.5f, 32.5f);
                CGContextAddLineToPoint(context, 15.0f, 32.5f);
                CGContextClosePath(context);
                CGContextFillPath(context);
                CGContextSetLineWidth(context, 2.0f);
                CGContextBeginPath(context);
                CGContextAddArc(context, 28.0f, 28.0f, 6.0f, -0.7853982f, 0.7853982f, 0);
                CGContextStrokePath(context);
                CGContextBeginPath(context);
                CGContextAddArc(context, 28.0f, 28.0f, 11.0f, -0.87266463f, 0.87266463f, 0);
                CGContextStrokePath(context);
                break;
            case 1:
                CGContextSetLineWidth(context, 2.0f);
                CGContextBeginPath(context);
                CGContextAddArc(context, 28.0f, 30.0f, 11.0f, 3.1415927f, 6.2831855f, 0);
                CGContextStrokePath(context);
                CGContextFillRect(context, CGRectMake(16.0f, 30.0f, 10.0f, 10.0f));
                CGContextFillRect(context, CGRectMake(35.0f, 30.0f, 10.0f, 10.0f));
                break;
            case 2:
                CGContextSetLineWidth(context, 2.5f);
                CGContextMoveToPoint(context, 20.0f, 20.0f);
                CGContextAddLineToPoint(context, 36.0f, 36.0f);
                CGContextMoveToPoint(context, 36.0f, 20.0f);
                CGContextAddLineToPoint(context, 20.0f, 36.0f);
                break;
            case 3:
                CGContextSetLineWidth(context, 2.0f);
                CGContextMoveToPoint(context, 28.0f, 17.0f);
                CGContextAddLineToPoint(context, 28.0f, 32.0f);
                CGContextMoveToPoint(context, 23.0f, 22.0f);
                CGContextAddLineToPoint(context, 28.0f, 17.0f);
                CGContextAddLineToPoint(context, 33.0f, 22.0f);
                CGContextMoveToPoint(context, 23.0f, 27.0f);
                CGContextAddLineToPoint(context, 20.0f, 27.0f);
                CGContextAddLineToPoint(context, 20.0f, 39.0f);
                CGContextAddLineToPoint(context, 36.0f, 39.0f);
                CGContextAddLineToPoint(context, 36.0f, 27.0f);
                CGContextAddLineToPoint(context, 33.0f, 27.0f);
                break;
            default:
                break;
        }
        if (icon == 0 || icon == 1 || icon == 2 || icon == 3)
            CGContextStrokePath(context);

        UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        _iconView.image = image;
    }

    _textLabel.text = text;
    [self setNeedsLayout];
}

- (void)setHighlighted:(BOOL)highlighted
{
    [super setHighlighted:highlighted];
    self.alpha = highlighted ? 0.6f : 1.0f;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event
{
    if (!self.userInteractionEnabled || self.hidden || self.alpha < 0.01f)
        return nil;
    if (CGRectContainsPoint(CGRectInset(self.bounds, -8.0f, -8.0f), point))
        return self;
    return [super hitTest:point withEvent:event];
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGSize size = [_textLabel sizeThatFits:CGSizeMake(150.0f, 100.0f)];
    _textLabel.frame = CGRectMake(floorf((56.0f - size.width) * 0.5f), 64.0f, ceilf(size.width), ceilf(size.height));
}

@end
