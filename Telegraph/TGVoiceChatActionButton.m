#import "TGVoiceChatActionButton.h"

#import <float.h>
#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "TGPresentation.h"
#import "TGVoiceBlobView.h"
#import "TGVoiceChatAnimationCompletion.h"
#import "TGVoiceChatAnimationView.h"

@interface TGVoiceChatActionButton () {
    CAShapeLayer *_backgroundCircleLayer;
    CAShapeLayer *_foregroundCircleLayer;
    CAShapeLayer *_growingForegroundCircleLayer;
    CALayer *_foregroundLayer;
    CALayer *_gradientLayer;
    CALayer *_maskLayer;
    CALayer *_maskGlowLayer;
    CAShapeLayer *_maskProgressLayer;
    CAShapeLayer *_maskCircleLayer;
    TGVoiceBlobView *_maskBlobView;
    TGVoiceChatAnimationView *_iconView;
    UILabel *_titleLabel;
    UILabel *_subtitleLabel;
    int _backgroundState;
    int _transition;
    bool _hasBackgroundState;
    bool _isActive;
    bool _animatingDisappearance;
    bool _disableGlowAnimations;
    bool _inHierarchy;
    int _animationGeneration;
    CGPoint _gradientStartPoint;
    int _gradientType;
    int _iconState;
    int _previousIconState;
    CGSize _previousSize;
    void (^_colorsUpdated)(UIColor *, UIColor *);
    bool _wasActiveWhenPressed;
    int _state;
    bool _pressing;
}

@end

static UIColor *TGVoiceChatModifiedAccentColor(float scale, float whiten)
{
    UIColor *accentColor = [TGPresentation current].pallete.accentColor;
    if (accentColor == nil)
        accentColor = [UIColor colorWithRed:0.0f green:0.498039f blue:1.0f alpha:1.0f];

    CGColorRef color = accentColor.CGColor;
    if (CGColorGetComponents(color) != NULL && CGColorGetNumberOfComponents(color) > 2)
    {
        const CGFloat *components = CGColorGetComponents(color);
        CGFloat result[3];
        for (int i = 0; i < 3; i++)
            result[i] = (components[i] + (1.0f - components[i]) * whiten) * scale;
        return [UIColor colorWithRed:result[0] green:result[1] blue:result[2] alpha:1.0f];
    }
    return accentColor;
}

static UIImage *TGVoiceChatGradientImage(NSArray *colors, NSArray *locations, CGFloat size, CGFloat radiusFactor)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), false, 1.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();

    NSMutableArray *cgColors = [[NSMutableArray alloc] init];
    for (UIColor *color in colors)
        [cgColors addObject:(__bridge id)color.CGColor];

    CGFloat locationValues[8];
    NSUInteger locationCount = MIN(locations.count, (NSUInteger)8);
    for (NSUInteger i = 0; i < locationCount; i++)
        locationValues[i] = [locations[i] doubleValue];

    CGGradientRef gradient = CGGradientCreateWithColors(colorSpace, (__bridge CFArrayRef)cgColors, locationValues);
    CGPoint center = CGPointMake(size * 0.5f, size * 0.5f);
    CGContextDrawRadialGradient(context, gradient, center, 0.0f, center, size * radiusFactor, kCGGradientDrawsAfterEndLocation);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(colorSpace);

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

@implementation TGVoiceChatActionButton

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.backgroundColor = [UIColor clearColor];
        _backgroundState = 0;
        _transition = -1;
        _iconState = 5;
        _previousIconState = -1;
        _gradientStartPoint = CGPointMake(1.0f, 0.0f);
        _gradientType = 1;

        UIColor *normalColor = [UIColor colorWithRed:0.172549f green:0.172549f blue:0.180392f alpha:1.0f];
        float pixel = (float)TGScreenPixel;

        _backgroundCircleLayer = [[CAShapeLayer alloc] init];
        _backgroundCircleLayer.fillColor = normalColor.CGColor;
        CGMutablePathRef backgroundPath = CGPathCreateMutable();
        CGPathAddEllipseInRect(backgroundPath, NULL, CGRectMake(0.0f, 0.0f, 112.0f, 112.0f));
        _backgroundCircleLayer.path = backgroundPath;
        CGPathRelease(backgroundPath);
        [self.layer addSublayer:_backgroundCircleLayer];

        _foregroundLayer = [[CALayer alloc] init];
        [self.layer addSublayer:_foregroundLayer];

        float circleSide = 112.0f - (3.0f + pixel);
        CGMutablePathRef circlePath = CGPathCreateMutable();
        CGPathAddEllipseInRect(circlePath, NULL, CGRectMake(0.0f, 0.0f, circleSide, circleSide));

        _foregroundCircleLayer = [[CAShapeLayer alloc] init];
        _foregroundCircleLayer.fillColor = normalColor.CGColor;
        _foregroundCircleLayer.path = circlePath;
        _foregroundCircleLayer.transform = CATransform3DMakeScale(0.0001f, 0.0001f, 1.0f);
        _foregroundCircleLayer.hidden = true;
        [self.layer addSublayer:_foregroundCircleLayer];

        _growingForegroundCircleLayer = [[CAShapeLayer alloc] init];
        _growingForegroundCircleLayer.fillColor = normalColor.CGColor;
        _growingForegroundCircleLayer.path = circlePath;
        _growingForegroundCircleLayer.hidden = true;
        [self.layer addSublayer:_growingForegroundCircleLayer];
        CGPathRelease(circlePath);

        _gradientLayer = [self createGradientLayerWithType:1];
        [_foregroundLayer addSublayer:_gradientLayer];

        _maskLayer = [[CALayer alloc] init];
        _foregroundLayer.mask = _maskLayer;

        _maskGlowLayer = [[CALayer alloc] init];
        UIColor *glowStart = [UIColor colorWithWhite:1.0f alpha:0.4f];
        UIColor *glowEnd = [UIColor colorWithWhite:1.0f alpha:0.0f];
        _maskGlowLayer.contents = (__bridge id)TGVoiceChatGradientImage(@[glowStart, glowEnd], @[@0.0, @1.0], 128.0f, 0.5f).CGImage;
        _maskGlowLayer.transform = CATransform3DMakeScale(0.3f, 0.3f, 1.0f);
        _maskGlowLayer.hidden = true;
        [_maskLayer addSublayer:_maskGlowLayer];

        _maskProgressLayer = [[CAShapeLayer alloc] init];
        _maskProgressLayer.strokeColor = [UIColor whiteColor].CGColor;
        _maskProgressLayer.fillColor = [UIColor clearColor].CGColor;
        _maskProgressLayer.lineWidth = 3.0f + pixel;
        _maskProgressLayer.lineCap = kCALineCapRound;
        CGMutablePathRef progressPath = CGPathCreateMutable();
        CGPathAddArc(progressPath, NULL, 59.0f, 59.0f, 56.0f, 0.0f, 2.0f * (float)M_PI, false);
        _maskProgressLayer.path = progressPath;
        CGPathRelease(progressPath);
        [_maskLayer addSublayer:_maskProgressLayer];

        _maskBlobView = [[TGVoiceBlobView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 190.0f, 190.0f) maxLevel:1.5f smallBlobRange:(TGVoiceBlobRange){0.0f, 0.0f} mediumBlobRange:(TGVoiceBlobRange){0.69f, 0.87f} bigBlobRange:(TGVoiceBlobRange){0.71f, 1.0f} mediumAlpha:0.5f bigAlpha:0.21f];
        [_maskBlobView setColor:[UIColor whiteColor] animated:false];
        _maskBlobView.hidden = true;
        __weak TGVoiceChatActionButton *weakSelf = self;
        _maskBlobView.scaleUpdated = ^(float level) {
            TGVoiceChatActionButton *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                if (strongSelf->_isActive)
                    [strongSelf updateGlowScale:@(level)];
                else
                    [strongSelf updateGlowScale:nil];
            }
        };
        [_maskLayer addSublayer:_maskBlobView.layer];

        _maskCircleLayer = [[CAShapeLayer alloc] init];
        _maskCircleLayer.fillColor = [UIColor whiteColor].CGColor;
        _maskCircleLayer.hidden = true;
        [_maskLayer addSublayer:_maskCircleLayer];

        _iconView = [[TGVoiceChatAnimationView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 100.0f, 100.0f)];
        [self addSubview:_iconView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.textColor = [UIColor whiteColor];
        _titleLabel.font = TGSystemFontOfSize(15.0f);
        _titleLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_titleLabel];

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.backgroundColor = [UIColor clearColor];
        _subtitleLabel.textColor = [UIColor whiteColor];
        _subtitleLabel.font = TGSystemFontOfSize(13.0f);
        _subtitleLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_subtitleLabel];
    }
    return self;
}

- (NSArray *)colorsForGradientType:(int)type
{
    if (type == 3)
    {
        return @[
            [UIColor colorWithRed:0.937255f green:0.262745f blue:0.423529f alpha:1.0f],
            [UIColor colorWithRed:0.196078f green:0.321569f blue:0.937255f alpha:1.0f],
            [UIColor colorWithRed:0.196078f green:0.321569f blue:0.937255f alpha:1.0f]
        ];
    }
    if (type == 0)
    {
        return @[
            [UIColor colorWithRed:0.0f green:0.627451f blue:0.72549f alpha:1.0f],
            [UIColor colorWithRed:0.2f green:0.776471f blue:0.34902f alpha:1.0f],
            [UIColor colorWithRed:0.2f green:0.776471f blue:0.34902f alpha:1.0f]
        ];
    }
    return @[
        TGVoiceChatModifiedAccentColor(1.0f, 0.3f),
        TGVoiceChatModifiedAccentColor(1.0f, 0.0f),
        TGVoiceChatModifiedAccentColor(1.0f, 0.0f)
    ];
}

- (UIImage *)gradientImageForType:(int)type
{
    static NSMutableDictionary *cache = nil;
    if (cache == nil)
        cache = [[NSMutableDictionary alloc] init];

    int keyType = type == 2 ? 1 : type;
    id key = nil;
    if (keyType == 1)
        key = @[@1, TGVoiceChatModifiedAccentColor(1.0f, 0.0f)];
    else
        key = @(type);

    UIImage *image = cache[key];
    if (image == nil)
    {
        NSArray *colors = [self colorsForGradientType:type];
        image = TGVoiceChatGradientImage(colors, @[@0.0, @0.55, @1.0], 156.0f, 0.3076923f);
        cache[key] = image;
    }
    return image;
}

- (CALayer *)createGradientLayerWithType:(int)type
{
    CALayer *layer = [[CALayer alloc] init];
    layer.contents = (__bridge id)[self gradientImageForType:type].CGImage;
    layer.bounds = CGRectMake(0.0f, 0.0f, 780.0f, 780.0f);
    return layer;
}

- (CGRect)areaRect
{
    CGRect bounds = self.bounds;
    return CGRectMake((bounds.size.width - 300.0f) * 0.5f, (bounds.size.height - 300.0f) * 0.5f, 300.0f, 300.0f);
}

- (CGPoint)gradientPositionForStartPoint:(CGPoint)startPoint
{
    CGRect area = [self areaRect];
    return CGPointMake(area.origin.x + startPoint.x * area.size.width, area.origin.y + startPoint.y * area.size.height);
}

- (void)setupGradientAnimations
{
    if ([_gradientLayer animationForKey:@"movement"] != nil)
        return;

    float level = _maskBlobView.presentationAudioLevel;
    CGPoint startPoint;
    if (level <= 0.22f)
    {
        float randomA = (float)arc4random_uniform(1000) / 1000.0f;
        float randomB = (float)arc4random_uniform(1000) / 1000.0f;
        if (level <= 0.01f)
        {
            startPoint = CGPointMake(randomB * 0.2f + 0.25f, randomA * 0.15f + 0.6f);
        }
        else
        {
            startPoint = CGPointMake(0.15f + randomB * 0.3f, 0.57f + randomA * 0.28f);
        }
    }
    else
    {
        float randomA = (float)arc4random_uniform(1000) / 1000.0f;
        float randomB = (float)arc4random_uniform(1000) / 1000.0f;
        startPoint = CGPointMake(0.15f + randomB * 0.2f, 0.9f + randomA * 0.1f);
    }

    CGPoint previousPosition = [self gradientPositionForStartPoint:_gradientStartPoint];
    CGPoint nextPosition = [self gradientPositionForStartPoint:startPoint];
    _gradientStartPoint = startPoint;

    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _gradientLayer.position = nextPosition;
    [CATransaction commit];

    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"position"];
    animation.fromValue = [NSValue valueWithCGPoint:previousPosition];
    animation.toValue = [NSValue valueWithCGPoint:nextPosition];
    animation.duration = 0.8f + ((float)arc4random_uniform(1000) / 1000.0f) * 0.6f;

    __weak TGVoiceChatActionButton *weakSelf = self;
    animation.delegate = [[TGVoiceChatAnimationCompletion alloc] initWithCompletion:^{
        TGVoiceChatActionButton *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_inHierarchy)
            [strongSelf setupGradientAnimations];
    }];
    [_gradientLayer addAnimation:animation forKey:@"movement"];
}

- (void)addAnimation:(CAAnimation *)animation toLayer:(CALayer *)layer forKey:(NSString *)key completion:(void (^)(void))completion
{
    if (completion != nil)
        animation.delegate = [[TGVoiceChatAnimationCompletion alloc] initWithCompletion:completion];
    [layer addAnimation:animation forKey:key];
}

- (CABasicAnimation *)animationWithKeyPath:(NSString *)keyPath from:(id)from to:(id)to duration:(double)duration timing:(NSString *)timing
{
    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:keyPath];
    animation.fromValue = from;
    animation.toValue = to;
    animation.duration = duration;
    if (timing != nil)
        animation.timingFunction = [CAMediaTimingFunction functionWithName:timing];
    return animation;
}

- (CABasicAnimation *)springScaleAnimationFrom:(float)from to:(float)to duration:(double)duration
{
    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
    animation.fromValue = @(from);
    animation.toValue = @(to);
    animation.duration = duration;
    animation.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.32f :1.3f :0.5f :1.0f];
    return animation;
}

- (float)presentationScaleOfLayer:(CALayer *)layer fallback:(float)fallback
{
    NSNumber *value = [[layer presentationLayer] valueForKeyPath:@"transform.scale.x"];
    if (value == nil)
        value = [layer valueForKeyPath:@"transform.scale.x"];
    if (value == nil)
        return fallback;
    return (float)[value doubleValue];
}

- (void)setupProgressAnimations
{
    if ([_maskProgressLayer animationForKey:@"progressRotation"] != nil)
        return;

    _maskProgressLayer.hidden = false;

    CABasicAnimation *rotation = [self animationWithKeyPath:@"transform.rotation.z" from:@0.0 to:@(2.0 * M_PI) duration:1.0 timing:kCAMediaTimingFunctionLinear];
    rotation.repeatCount = HUGE_VALF;
    [_maskProgressLayer addAnimation:rotation forKey:@"progressRotation"];

    CABasicAnimation *shrink = [self animationWithKeyPath:@"strokeEnd" from:@1.0 to:@0.0 duration:1.0 timing:nil];
    CABasicAnimation *grow = [self animationWithKeyPath:@"strokeEnd" from:@0.0 to:@1.0 duration:1.0 timing:nil];
    grow.beginTime = 1.0;
    CABasicAnimation *growthRotation = [self animationWithKeyPath:@"transform.rotation.z" from:@0.0 to:@(2.0 * M_PI) duration:1.0 timing:nil];
    growthRotation.additive = true;
    growthRotation.beginTime = 1.0;

    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = @[shrink, grow, growthRotation];
    group.duration = 2.0;
    group.repeatCount = HUGE_VALF;
    [_maskProgressLayer addAnimation:group forKey:@"progressGrowth"];
}

- (void)updateGlowScale:(NSNumber *)scale
{
    if (_disableGlowAnimations)
        return;

    if (scale != nil)
    {
        float targetScale = (float)[scale doubleValue] * 0.11f + 0.89f;
        [CATransaction begin];
        [CATransaction setDisableActions:true];
        _maskGlowLayer.transform = CATransform3DMakeScale(targetScale, targetScale, 1.0f);
        [CATransaction commit];
    }
    else
    {
        float currentScale = [self presentationScaleOfLayer:_maskGlowLayer fallback:0.89f];
        float targetScale = _isActive ? 0.89f : 0.85f;
        if (fabsf(targetScale - currentScale) > 0.03f)
        {
            _maskGlowLayer.transform = CATransform3DMakeScale(targetScale, targetScale, 1.0f);
            CABasicAnimation *animation = [self animationWithKeyPath:@"transform.scale" from:@(currentScale) to:@(targetScale) duration:0.3 timing:kCAMediaTimingFunctionEaseInEaseOut];
            [_maskGlowLayer addAnimation:animation forKey:@"glowScale"];
        }
    }
}

- (void)updateGlowAndGradientWithType:(int)type previousType:(NSNumber *)previousType animated:(bool)animated
{
    float fallback = 0.8f;
    if (previousType != nil)
        fallback = [previousType intValue] == 0 ? 0.95f : 0.8f;
    float currentScale = [self presentationScaleOfLayer:_maskGlowLayer fallback:fallback];

    UIColor *normalColor = nil;
    UIColor *activeColor = nil;
    float glowScale = 0.85f;

    switch (type)
    {
        case 0:
            normalColor = [UIColor colorWithRed:0.07451f green:0.294118f blue:0.133333f alpha:1.0f];
            activeColor = [UIColor colorWithRed:0.2f green:0.776471f blue:0.34902f alpha:1.0f];
            glowScale = 0.89f;
            break;
        case 1:
            normalColor = TGVoiceChatModifiedAccentColor(0.36f, 0.0f);
            activeColor = TGVoiceChatModifiedAccentColor(1.0f, 0.0f);
            break;
        case 2:
            normalColor = nil;
            activeColor = TGVoiceChatModifiedAccentColor(1.0f, 0.0f);
            glowScale = 0.3f;
            break;
        case 3:
            normalColor = [UIColor colorWithRed:0.141176f green:0.188235f blue:0.419608f alpha:1.0f];
            activeColor = [UIColor colorWithRed:0.196078f green:0.321569f blue:0.937255f alpha:1.0f];
            break;
        default:
            break;
    }

    if (_colorsUpdated != nil)
        _colorsUpdated(normalColor, activeColor);

    _maskGlowLayer.transform = CATransform3DMakeScale(glowScale, glowScale, 1.0f);
    if (previousType != nil)
    {
        CABasicAnimation *animation = [self animationWithKeyPath:@"transform.scale" from:@(currentScale) to:@(glowScale) duration:0.3 timing:kCAMediaTimingFunctionEaseInEaseOut];
        [_maskGlowLayer addAnimation:animation forKey:@"glowScale"];
    }
    else if (animated)
    {
        CABasicAnimation *animation = [self springScaleAnimationFrom:currentScale to:glowScale duration:0.45];
        [_maskGlowLayer addAnimation:animation forKey:@"glowScale"];
    }

    int previousGradientType = _gradientType;
    _gradientType = type;
    int mappedPreviousType = previousGradientType == 2 ? 1 : previousGradientType;
    int mappedType = type == 2 ? 1 : type;
    if (mappedType != mappedPreviousType)
    {
        CALayer *oldGradientLayer = _gradientLayer;
        CALayer *newGradientLayer = [self createGradientLayerWithType:type];
        [CATransaction begin];
        [CATransaction setDisableActions:true];
        newGradientLayer.position = oldGradientLayer.position;
        [_foregroundLayer addSublayer:newGradientLayer];
        [CATransaction commit];
        _gradientLayer = newGradientLayer;

        CAAnimation *movementAnimation = [oldGradientLayer animationForKey:@"movement"];
        if (movementAnimation != nil)
        {
            CAAnimation *copiedAnimation = [movementAnimation copy];
            copiedAnimation.delegate = nil;
            [newGradientLayer addAnimation:copiedAnimation forKey:@"movementCopy"];
        }

        if (animated)
        {
            CABasicAnimation *opacityAnimation = [self animationWithKeyPath:@"opacity" from:@0.0 to:@1.0 duration:0.3 timing:kCAMediaTimingFunctionLinear];
            [newGradientLayer addAnimation:opacityAnimation forKey:@"opacity"];
            TGDispatchAfter(0.3, dispatch_get_main_queue(), ^{
                [oldGradientLayer removeFromSuperlayer];
            });
        }
        else
        {
            [oldGradientLayer removeFromSuperlayer];
        }
    }
}

- (void)setLayer:(CALayer *)layer hidden:(bool)hidden
{
    [CATransaction begin];
    [CATransaction setDisableActions:true];
    layer.hidden = hidden;
    [CATransaction commit];
}

- (void)showBlobWithSpringFrom:(float)from duration:(double)duration
{
    _maskBlobView.hidden = false;
    [_maskBlobView startAnimating:false];
    CABasicAnimation *animation = [self springScaleAnimationFrom:from to:1.0f duration:duration];
    [_maskBlobView.layer addAnimation:animation forKey:@"appear"];
}

- (void)hideBlobAnimatedWithGeneration:(int)generation
{
    [_maskBlobView startAnimating:false];
    CABasicAnimation *animation = [self animationWithKeyPath:@"transform.scale" from:@1.0 to:@0.0001 duration:0.15 timing:nil];
    animation.removedOnCompletion = false;
    animation.fillMode = kCAFillModeForwards;

    __weak TGVoiceChatActionButton *weakSelf = self;
    [self addAnimation:animation toLayer:_maskBlobView.layer forKey:@"appear" completion:^{
        TGVoiceChatActionButton *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_animationGeneration == generation && strongSelf->_backgroundState == 0)
        {
            strongSelf->_maskBlobView.hidden = true;
            [strongSelf->_maskBlobView stopAnimatingWithDuration:0.0];
            [strongSelf->_maskBlobView.layer removeAnimationForKey:@"appear"];
        }
    }];
}

- (void)playMuteAnimation
{
    [self hideBlobAnimatedWithGeneration:_animationGeneration];
}

- (void)playDeactivationAnimation
{
    if (_animatingDisappearance)
        return;
    _animatingDisappearance = true;
    int generation = _animationGeneration;
    [self setLayer:_growingForegroundCircleLayer hidden:false];
    _disableGlowAnimations = true;
    [_maskGlowLayer removeAllAnimations];
    [self updateGlowAndGradientWithType:2 previousType:nil animated:true];
    [self hideBlobAnimatedWithGeneration:generation];

    CABasicAnimation *animation = [self animationWithKeyPath:@"transform.scale" from:@0.0001 to:@1.0 duration:0.15 timing:kCAMediaTimingFunctionEaseOut];
    animation.removedOnCompletion = false;
    animation.fillMode = kCAFillModeForwards;

    __weak TGVoiceChatActionButton *weakSelf = self;
    [self addAnimation:animation toLayer:_growingForegroundCircleLayer forKey:@"insideGrowth" completion:^{
        TGVoiceChatActionButton *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_animatingDisappearance = false;
            strongSelf->_disableGlowAnimations = false;
            [strongSelf setLayer:strongSelf->_growingForegroundCircleLayer hidden:true];
            if (strongSelf->_backgroundState == 0)
            {
                [CATransaction begin];
                [CATransaction setDisableActions:true];
                strongSelf->_maskGlowLayer.hidden = true;
                strongSelf->_maskCircleLayer.hidden = true;
                [strongSelf->_growingForegroundCircleLayer removeAllAnimations];
                [CATransaction commit];
            }
        }
    }];
}

- (void)playActivationAnimation:(bool)active
{
    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _maskCircleLayer.hidden = false;
    _maskProgressLayer.hidden = true;
    _maskGlowLayer.hidden = false;
    [CATransaction commit];

    [_maskGlowLayer removeAllAnimations];
    [self updateGlowAndGradientWithType:!active previousType:nil animated:true];
    [self showBlobWithSpringFrom:0.1f duration:0.45];
}

- (void)playConnectionAnimationWithType:(int)type completion:(void (^)(void))completion
{
    CALayer *presentationLayer = [_maskProgressLayer presentationLayer];
    NSNumber *rotationValue = [presentationLayer valueForKeyPath:@"transform.rotation.z"];
    float currentRotation = rotationValue != nil ? (float)[rotationValue doubleValue] : 0.0f;
    NSNumber *strokeValue = [presentationLayer valueForKey:@"strokeEnd"];
    float currentStroke = strokeValue != nil ? (float)[strokeValue doubleValue] : 1.0f;

    [_maskProgressLayer removeAnimationForKey:@"progressGrowth"];
    [_maskProgressLayer removeAnimationForKey:@"progressRotation"];

    float remaining = 1.0f - currentStroke;
    double duration = remaining * 0.3;
    if (duration <= 0.01)
        duration = 0.01;

    CABasicAnimation *strokeAnimation = [self animationWithKeyPath:@"strokeEnd" from:@(currentStroke) to:@1.0 duration:duration timing:kCAMediaTimingFunctionEaseIn];
    CABasicAnimation *rotationAnimation = [self animationWithKeyPath:@"transform.rotation.z" from:@(currentRotation) to:@(currentRotation + 2.0 * M_PI) duration:duration timing:kCAMediaTimingFunctionEaseIn];
    rotationAnimation.additive = true;

    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = @[strokeAnimation, rotationAnimation];
    group.duration = duration;

    __weak TGVoiceChatActionButton *weakSelf = self;
    [self addAnimation:group toLayer:_maskProgressLayer forKey:@"progressCompletion" completion:^{
        TGVoiceChatActionButton *strongSelf = weakSelf;
        if (strongSelf == nil || strongSelf->_backgroundState == 0)
            return;

        [CATransaction begin];
        [CATransaction setDisableActions:true];
        strongSelf->_foregroundCircleLayer.hidden = false;
        strongSelf->_foregroundCircleLayer.transform = CATransform3DIdentity;
        strongSelf->_maskCircleLayer.hidden = false;
        strongSelf->_maskProgressLayer.hidden = true;
        strongSelf->_maskGlowLayer.hidden = false;
        [CATransaction commit];

        if (completion != nil)
            completion();

        [strongSelf updateGlowAndGradientWithType:type previousType:nil animated:true];
        [strongSelf showBlobWithSpringFrom:0.1f duration:0.45];

        __weak TGVoiceChatActionButton *weakInner = weakSelf;
        CABasicAnimation *shrinkAnimation = [strongSelf animationWithKeyPath:@"transform.scale" from:@1.0 to:@0.0001 duration:0.15 timing:kCAMediaTimingFunctionEaseIn];
        shrinkAnimation.removedOnCompletion = false;
        shrinkAnimation.fillMode = kCAFillModeForwards;
        [strongSelf addAnimation:shrinkAnimation toLayer:strongSelf->_foregroundCircleLayer forKey:@"insideShrink" completion:^{
            TGVoiceChatActionButton *innerSelf = weakInner;
            if (innerSelf != nil)
            {
                [CATransaction begin];
                [CATransaction setDisableActions:true];
                innerSelf->_foregroundCircleLayer.hidden = true;
                innerSelf->_foregroundCircleLayer.transform = CATransform3DMakeScale(0.0001f, 0.0001f, 1.0f);
                innerSelf->_maskCircleLayer.hidden = true;
                innerSelf->_maskProgressLayer.hidden = true;
                innerSelf->_maskGlowLayer.hidden = true;
                [CATransaction commit];
            }
        }];
    }];
}

- (void)updateAnimations
{
    if (!_inHierarchy)
    {
        [_gradientLayer removeAllAnimations];
        [_growingForegroundCircleLayer removeAllAnimations];
        [_maskGlowLayer removeAllAnimations];
        [_maskProgressLayer removeAllAnimations];
        [_maskBlobView stopAnimatingWithDuration:0.0];
        return;
    }

    [self setupGradientAnimations];
    int transition = _transition;
    _transition = -1;

    int backgroundState = _backgroundState;
    if (backgroundState == 2 || backgroundState == 3)
    {
        if (transition == 1)
        {
            [self playActivationAnimation:backgroundState == 3];
            _isActive = backgroundState == 3;
        }
        else if (transition == 0)
        {
            __weak TGVoiceChatActionButton *weakSelf = self;
            [self playConnectionAnimationWithType:backgroundState != 3 completion:^{
                TGVoiceChatActionButton *strongSelf = weakSelf;
                if (strongSelf != nil)
                    strongSelf->_isActive = backgroundState == 3;
            }];
        }
        else if (transition == 2 || transition == 3)
        {
            [self updateGlowAndGradientWithType:backgroundState != 3 previousType:@(transition != 3) animated:true];
            _isActive = backgroundState == 3;
        }
        else if ([_maskBlobView isHidden])
        {
            [self updateGlowAndGradientWithType:backgroundState != 3 previousType:nil animated:false];
            [CATransaction begin];
            [CATransaction setDisableActions:true];
            _maskCircleLayer.hidden = false;
            _maskProgressLayer.hidden = true;
            _maskGlowLayer.hidden = false;
            [CATransaction commit];
            _maskBlobView.hidden = false;
            [_maskBlobView startAnimating:true];
            _isActive = backgroundState == 3;
        }
        else
        {
            [_maskBlobView startAnimating:true];
        }
    }
    else if (backgroundState == 1)
    {
        _isActive = false;
        if (transition == 0)
        {
            [self playConnectionAnimationWithType:3 completion:nil];
        }
        else if (transition == 2 || transition == 3)
        {
            [self updateGlowAndGradientWithType:3 previousType:@(transition != 3) animated:true];
            [self playMuteAnimation];
        }
        else if ([_maskBlobView isHidden])
        {
            [self updateGlowAndGradientWithType:3 previousType:nil animated:false];
            [CATransaction begin];
            [CATransaction setDisableActions:true];
            _maskCircleLayer.hidden = false;
            _maskProgressLayer.hidden = true;
            _maskGlowLayer.hidden = false;
            [CATransaction commit];
            [self showBlobWithSpringFrom:0.1f duration:0.45];
        }
        else
        {
            [_maskBlobView startAnimating:true];
        }
    }
    else if (backgroundState == 0)
    {
        if (transition != -1)
        {
            [self updateGlowScale:nil];
            if (transition != 0)
                [self playDeactivationAnimation];
        }
        [self setupProgressAnimations];
        _isActive = false;
    }
}

- (void)updateBackgroundState:(int)state animated:(bool)animated
{
    if (!_hasBackgroundState)
    {
        _hasBackgroundState = true;
        _animationGeneration++;
        _transition = -1;
        _backgroundState = state;
    }
    else if (_backgroundState != state)
    {
        _animationGeneration++;
        _transition = animated ? _backgroundState : -1;
        _backgroundState = state;
    }
    [self updateAnimations];
}

- (void)enqueueIconState:(int)state
{
    int previousIconState = _iconState;
    if (previousIconState == state)
        return;
    _iconState = state;
    if (state != 0)
        _iconView.alpha = 1.0f;

    NSString *animationName = nil;
    bool showFirstFrame = false;
    bool shouldPlay = false;

    switch (previousIconState)
    {
        case 0:
            if (state == 1)
            {
                animationName = @"VoiceStart";
                showFirstFrame = true;
            }
            break;
        case 1:
            if (state == 5)
            {
                animationName = @"VoiceStart";
                shouldPlay = true;
            }
            break;
        case 2:
            if (state == 6)
            {
                animationName = @"VoiceSetReminderToRaiseHand";
                shouldPlay = true;
            }
            else if (state == 5)
            {
                animationName = @"VoiceSetReminderToMute";
                shouldPlay = true;
            }
            else if (state == 3)
            {
                animationName = @"VoiceCancelReminder";
                shouldPlay = true;
            }
            break;
        case 3:
            if (state == 6)
            {
                animationName = @"VoiceCancelReminderToRaiseHand";
                shouldPlay = true;
            }
            else if (state == 5)
            {
                animationName = @"VoiceCancelReminderToMute";
                shouldPlay = true;
            }
            else if (state == 2)
            {
                animationName = @"VoiceSetReminder";
                shouldPlay = true;
            }
            break;
        case 4:
            if (state == 6)
            {
                animationName = @"VoiceUnmuteToRaiseHand";
                shouldPlay = true;
            }
            else if (state == 5)
            {
                animationName = @"VoiceMute";
                shouldPlay = true;
            }
            break;
        case 5:
            if (state == 0)
            {
                _iconView.alpha = 0.0f;
            }
            else if (state == 1)
            {
                animationName = @"VoiceStart";
                showFirstFrame = true;
            }
            else if (state == 2)
            {
                animationName = @"VoiceSetReminderToRaiseHand";
                showFirstFrame = true;
            }
            else if (state == 3)
            {
                animationName = @"VoiceCancelReminderToRaiseHand";
                showFirstFrame = true;
            }
            else if (state == 4)
            {
                animationName = @"VoiceUnmute";
                shouldPlay = true;
            }
            else if (state == 6)
            {
                animationName = @"VoiceMuteToRaiseHand";
                shouldPlay = true;
            }
            break;
        case 6:
            if (state == 4 || state == 5)
            {
                animationName = @"VoiceRaiseHandToMute";
                shouldPlay = true;
            }
            break;
        default:
            break;
    }

    if (animationName != nil)
    {
        if (shouldPlay)
            [_iconView playAnimationNamed:animationName];
        else if (showFirstFrame)
            [_iconView showFirstFrameOfAnimationNamed:animationName];
    }
}

- (void)playRandomHandAnimation
{
    if (_iconState != 6)
        return;

    NSString *currentName = _iconView.currentName;
    if ([currentName hasPrefix:@"VoiceHand_"] && _iconView.isPlaying)
        return;

    float randomValue = (float)arc4random_uniform(1000) / 1000.0f;
    NSArray *names = nil;
    if (randomValue <= 0.01f)
        names = @[@"VoiceHand_5", @"VoiceHand_6"];
    else if (randomValue <= 0.05f)
        names = @[@"VoiceHand_9", @"VoiceHand_10"];
    else
        names = @[@"VoiceHand_1", @"VoiceHand_2", @"VoiceHand_3", @"VoiceHand_4", @"VoiceHand_7", @"VoiceHand_8"];

    NSUInteger index = arc4random_uniform((uint32_t)names.count);
    [_iconView playAnimationNamed:names[index]];
}

- (void)setState:(int)state title:(NSString *)title subtitle:(NSString *)subtitle animated:(bool)animated
{
    int previousState = _state;
    _state = state;

    int backgroundState = 0;
    int iconState = 5;
    bool shouldAnimate = true;
    switch (state)
    {
        case 0:
            backgroundState = 0;
            iconState = _previousIconState == -1 ? 5 : _previousIconState;
            break;
        case 1:
            backgroundState = 2;
            iconState = 5;
            break;
        case 2:
            backgroundState = 3;
            iconState = 4;
            break;
        case 3:
            backgroundState = 1;
            iconState = 6;
            break;
        case 4:
        case 5:
        case 6:
            shouldAnimate = previousState != 0;
            backgroundState = 1;
            if (state == 4)
                iconState = 1;
            else if (state == 5)
                iconState = 2;
            else
                iconState = 3;
            break;
        default:
            backgroundState = 0;
            iconState = 5;
            break;
    }

    _previousIconState = iconState;

    if (_hasBackgroundState)
    {
        [self enqueueIconState:iconState];
    }
    else
    {
        _iconState = iconState;
        NSString *animationName = @"VoiceUnmute";
        bool showFirstFrame = false;
        switch (iconState)
        {
            case 1:
                animationName = @"VoiceStart";
                showFirstFrame = true;
                break;
            case 2:
                animationName = @"VoiceSetReminder";
                break;
            case 3:
                animationName = @"VoiceCancelReminder";
                break;
            case 4:
                animationName = @"VoiceMute";
                break;
            case 6:
                animationName = @"VoiceMuteToRaiseHand";
                break;
            default:
                animationName = @"VoiceUnmute";
                showFirstFrame = true;
                break;
        }
        if (showFirstFrame)
            [_iconView showFirstFrameOfAnimationNamed:animationName];
        else
            [_iconView showLastFrameOfAnimationNamed:animationName];
    }

    [self updateBackgroundState:backgroundState animated:shouldAnimate && animated];
    [self setTitle:title subtitle:subtitle animated:animated];
}

- (void)crossfadeLabel:(UILabel *)label text:(NSString *)text
{
    if ([label.text isEqualToString:text])
        return;

    if (label.text.length == 0 || label.alpha <= 0.0f)
    {
        label.text = text;
        return;
    }

    UILabel *oldLabel = [[UILabel alloc] initWithFrame:label.frame];
    oldLabel.backgroundColor = [UIColor clearColor];
    oldLabel.font = label.font;
    oldLabel.textColor = label.textColor;
    oldLabel.textAlignment = label.textAlignment;
    oldLabel.text = label.text;
    [self insertSubview:oldLabel belowSubview:label];

    [UIView animateWithDuration:0.3 animations:^{
        oldLabel.alpha = 0.0f;
    } completion:^(BOOL finished) {
        (void)finished;
        [oldLabel removeFromSuperview];
    }];

    label.alpha = 0.0f;
    label.text = text;
    [UIView animateWithDuration:0.3 animations:^{
        label.alpha = 1.0f;
    }];
}

- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle animated:(bool)animated
{
    NSString *titleText = title != nil ? title : @"";
    NSString *subtitleText = subtitle != nil ? subtitle : @"";
    if (animated)
    {
        [self crossfadeLabel:_titleLabel text:titleText];
        [self crossfadeLabel:_subtitleLabel text:subtitleText];
    }
    else
    {
        _titleLabel.text = titleText;
        _subtitleLabel.text = subtitleText;
    }
    [self layoutLabels];
}

- (void)layoutLabels
{
    CGRect bounds = self.bounds;
    CGSize titleSize = [_titleLabel sizeThatFits:CGSizeMake(bounds.size.width, FLT_MAX)];
    CGSize subtitleSize = CGSizeZero;
    if (_subtitleLabel.text.length != 0)
        subtitleSize = [_subtitleLabel sizeThatFits:CGSizeMake(bounds.size.width, FLT_MAX)];

    CGFloat titleWidth = MIN(ceilf((float)titleSize.width), bounds.size.width);
    CGFloat titleHeight = ceilf((float)titleSize.height);
    CGFloat subtitleWidth = MIN(ceilf((float)subtitleSize.width), bounds.size.width);
    CGFloat subtitleHeight = ceilf((float)subtitleSize.height);

    CGFloat titleY = floorf((bounds.size.height - (titleHeight + subtitleHeight + 1.0f)) * 0.5f) + 84.0f;
    _titleLabel.frame = CGRectMake(floorf((bounds.size.width - titleWidth) * 0.5f), titleY, titleWidth, titleHeight);
    _subtitleLabel.frame = CGRectMake(floorf((bounds.size.width - subtitleWidth) * 0.5f), titleY + titleHeight + 1.0f, subtitleWidth, subtitleHeight);
}

- (void)updateLevel:(float)level
{
    [_maskBlobView updateLevel:level immediately:false];
}

- (void)setPressing:(bool)pressing
{
    if (_pressing == pressing)
        return;
    _pressing = pressing;

    if (!pressing)
    {
        _wasActiveWhenPressed = false;
    }
    else if (_state == 2)
    {
        _wasActiveWhenPressed = true;
    }

    float scale = pressing ? 0.9f : 1.0f;
    [UIView animateWithDuration:0.25 delay:0.0 options:(UIViewAnimationOptions)6 animations:^{
        _iconView.transform = CGAffineTransformMakeScale(scale, scale);
    } completion:nil];
}

- (bool)isPointInsideButton:(CGPoint)point
{
    CGRect bounds = self.bounds;
    CGFloat insetX = (bounds.size.width - 112.0f) * 0.5f;
    CGFloat insetY = (bounds.size.height - 112.0f) * 0.5f;
    return CGRectContainsPoint(CGRectInset(bounds, insetX, insetY), point);
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event
{
    if ([self isPointInsideButton:point])
    {
        UIView *hitView = [super hitTest:point withEvent:event];
        if (hitView != nil)
            return self;
    }
    return nil;
}

- (void)didMoveToWindow
{
    [super didMoveToWindow];
    bool inHierarchy = self.window != nil;
    if (_inHierarchy != inHierarchy)
    {
        _inHierarchy = inHierarchy;
        [self updateAnimations];
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGRect bounds = self.bounds;
    CGSize previousSize = _previousSize;
    bool sizeChanged = !(previousSize.width == bounds.size.width && previousSize.height == bounds.size.height);
    _previousSize = bounds.size;

    CGPoint center = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));
    float pixel = (float)TGScreenPixel;
    CGFloat circleInset = 3.0f + pixel;
    CGRect area = [self areaRect];

    CGFloat backgroundX = floorf((bounds.size.width - 112.0f) * 0.5f);
    CGFloat backgroundY = floorf((bounds.size.height - 112.0f) * 0.5f);

    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _backgroundCircleLayer.frame = CGRectMake(backgroundX, backgroundY, 112.0f, 112.0f);
    _foregroundCircleLayer.position = center;
    _foregroundCircleLayer.bounds = CGRectMake(0.0f, 0.0f, 112.0f - circleInset, 112.0f - circleInset);
    _growingForegroundCircleLayer.position = center;
    _growingForegroundCircleLayer.bounds = _foregroundCircleLayer.bounds;
    _foregroundLayer.frame = bounds;
    _maskLayer.frame = bounds;
    _maskCircleLayer.frame = bounds;

    if (sizeChanged)
    {
        CGRect circleRect = CGRectMake(backgroundX, backgroundY, 112.0f, 112.0f);
        CGRect insetCircle = CGRectInset(circleRect, -circleInset * 0.5f, -circleInset * 0.5f);
        CGMutablePathRef path = CGPathCreateMutable();
        CGPathAddEllipseInRect(path, NULL, insetCircle);
        _maskCircleLayer.path = path;
        CGPathRelease(path);
        _gradientLayer.position = [self gradientPositionForStartPoint:_gradientStartPoint];
    }

    _maskProgressLayer.frame = CGRectInset(CGRectMake(backgroundX, backgroundY, 112.0f, 112.0f), -3.0f, -3.0f);
    _maskGlowLayer.bounds = CGRectMake(0.0f, 0.0f, area.size.width, area.size.height);
    _maskGlowLayer.position = center;
    [CATransaction commit];

    _maskBlobView.frame = CGRectMake(area.origin.x + (area.size.width - 190.0f) * 0.5f, area.origin.y + (area.size.height - 190.0f) * 0.5f, 190.0f, 190.0f);
    [_maskBlobView setNeedsLayout];
    [_maskBlobView layoutIfNeeded];
    _iconView.bounds = CGRectMake(0.0f, 0.0f, 100.0f, 100.0f);
    _iconView.center = center;
    [self layoutLabels];
}

@end
