#import "TGOnegramWelcomeToggleView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "../OnegramPlatform/OGPlatformUIKit.h"
#import "TGPresentation.h"

@implementation TGOnegramWelcomeToggleView
{
    UIView *_circleView;
    UIImageView *_iconView;
    UILabel *_titleLabel;
    UILabel *_captionLabel;
    int _icon;
    TGPresentationPallete *_pallete;
    bool _on;
}

static UILabel *TGOnegramWelcomeCreateLabel(UIFont *font)
{
    UILabel *label = [[UILabel alloc] init];
    label.backgroundColor = [UIColor clearColor];
    label.font = font;
    label.textAlignment = NSTextAlignmentCenter;
    label.userInteractionEnabled = false;
    return label;
}

- (instancetype)initWithIcon:(int)icon title:(NSString *)title pallete:(TGPresentationPallete *)pallete
{
    self = [super initWithFrame:CGRectMake(0.0f, 0.0f, 44.0f, 58.0f)];
    if (self != nil)
    {
        _icon = icon;
        _pallete = pallete;

        _circleView = [[UIView alloc] initWithFrame:CGRectMake(3.0f, 0.0f, 38.0f, 38.0f)];
        _circleView.userInteractionEnabled = false;
        _circleView.layer.cornerRadius = 19.0f;
        _circleView.layer.borderWidth = 1.0f;
        [self addSubview:_circleView];

        _iconView = [[UIImageView alloc] initWithFrame:_circleView.bounds];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        [_circleView addSubview:_iconView];

        _titleLabel = TGOnegramWelcomeCreateLabel(TGSystemFontOfSize(11.0f));
        _titleLabel.text = title;
        _titleLabel.frame = CGRectMake(-5.5f, 42.0f, 56.0f, 15.0f);
        _titleLabel.adjustsFontSizeToFitWidth = true;
        OGPlatformSetLabelMinimumScaleFactor(_titleLabel, 0.8f);
        [self addSubview:_titleLabel];

        _captionLabel = TGOnegramWelcomeCreateLabel(TGSystemFontOfSize(10.0f));
        _captionLabel.numberOfLines = 3;
        _captionLabel.frame = CGRectMake(-5.5f, CGRectGetMaxY(_titleLabel.frame) + 1.0f, 56.0f, 39.0f);
        [self addSubview:_captionLabel];

        self.isAccessibilityElement = true;
        self.accessibilityLabel = title;
        [self applyState];
    }
    return self;
}

- (void)applyState
{
    bool enabled = self.enabled;
    bool effectiveOn = enabled && _on;

    UIColor *disabledColor = [_pallete.textColor colorWithAlphaComponent:0.25f];
    UIColor *selectedColor = enabled ? _pallete.secondaryTextColor : disabledColor;

    _circleView.backgroundColor = effectiveOn ? _pallete.accentColor : [UIColor clearColor];
    if (effectiveOn)
        _circleView.layer.borderColor = _pallete.accentColor.CGColor;
    else
        _circleView.layer.borderColor = [_pallete.textColor colorWithAlphaComponent:(enabled ? 0.25f : 0.12f)].CGColor;

    UIColor *iconColor = effectiveOn ? _pallete.accentContrastColor : selectedColor;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(20.0f, 20.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(context, iconColor.CGColor);
    CGContextSetFillColorWithColor(context, iconColor.CGColor);
    CGContextSetLineCap(context, kCGLineCapRound);
    CGContextSetLineJoin(context, kCGLineJoinRound);
    CGContextSetLineWidth(context, 1.6f);
    if (_icon != 0)
    {
        for (int i = -1; i < 2; i++)
        {
            CGFloat y = 10.0f + i * 5.0f;
            CGContextFillEllipseInRect(context, CGRectMake(2.5f, y - 1.25f, 2.5f, 2.5f));
            CGContextMoveToPoint(context, 8.0f, y);
            CGContextAddLineToPoint(context, 17.0f, y);
        }
    }
    else
    {
        for (int i = 0; i < 6; i++)
        {
            CGFloat angle = i * (M_PI / 3.0f) - (M_PI / 2.0f);
            CGFloat dx = cosf(angle);
            CGFloat dy = sinf(angle);
            CGContextMoveToPoint(context, 10.0f, 10.0f);
            CGContextAddLineToPoint(context, 10.0f + dx * 8.0f, 10.0f + dy * 8.0f);
            CGFloat innerX = 10.0f + dx * 0.62f * 8.0f;
            CGFloat innerY = 10.0f + dy * 0.62f * 8.0f;
            for (int j = -1; j <= 1; j += 2)
            {
                CGFloat branchAngle = angle + j * (M_PI / 4.0f);
                CGContextMoveToPoint(context, innerX, innerY);
                CGContextAddLineToPoint(context, innerX + cosf(branchAngle) * 2.6f, innerY + sinf(branchAngle) * 2.6f);
            }
        }
    }
    CGContextStrokePath(context);
    _iconView.image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    _titleLabel.textColor = effectiveOn ? _pallete.accentColor : selectedColor;
    _captionLabel.textColor = _pallete.secondaryTextColor;
    _captionLabel.alpha = enabled ? 0.0f : 1.0f;

    UIAccessibilityTraits traits = UIAccessibilityTraitButton;
    if (effectiveOn)
        traits |= UIAccessibilityTraitSelected;
    if (enabled)
    {
        self.accessibilityTraits = traits;
        self.accessibilityHint = nil;
    }
    else
    {
        self.accessibilityTraits = traits | UIAccessibilityTraitNotEnabled;
        self.accessibilityHint = _captionLabel.text;
    }
}

- (void)setOn:(bool)on animated:(bool)animated
{
    _on = on;
    [self applyState];
    if (animated)
    {
        _circleView.transform = CGAffineTransformMakeScale(0.82f, 0.82f);
        [UIView animateWithDuration:0.3 delay:0.0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction animations:^
        {
            _circleView.transform = CGAffineTransformIdentity;
        } completion:nil];
    }
}

- (void)setDisabledCaption:(NSString *)caption
{
    _captionLabel.text = caption;
    [self applyState];
}

- (void)setEnabled:(BOOL)enabled
{
    [super setEnabled:enabled];
    [self applyState];
}

- (void)setEnabled:(bool)enabled animated:(bool)animated
{
    if (self.enabled == enabled)
        return;
    if (animated)
    {
        [super setEnabled:enabled];
        [UIView transitionWithView:self duration:0.25 options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction animations:^
        {
            [self applyState];
        } completion:nil];
    }
    else
    {
        [self setEnabled:enabled];
    }
}

- (void)setHighlighted:(BOOL)highlighted
{
    [super setHighlighted:highlighted];
    _circleView.alpha = highlighted ? 0.6f : 1.0f;
}

- (bool)on
{
    return _on;
}

@end
