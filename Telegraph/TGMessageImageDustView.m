#import "TGMessageImageDustView.h"

#import <QuartzCore/QuartzCore.h>

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGImageUtils.h"

@interface TGMessageImageDustView ()
{
    CAEmitterLayer *_emitterLayer;
    bool _emitterUsesBehaviors;
    NSTimer *_attractorTimer;
    NSArray *_textureLayers;
    CGSize _layoutSize;
    CGFloat _layoutCornerRadius;
    CGFloat _cornerRadius;
}

@end

static Class TGMessageImageDustEmitterClass(void)
{
    static Class emitterClass = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        if (NSClassFromString(@"CAEmitterCell") != Nil)
            emitterClass = NSClassFromString(@"CAEmitterLayer");
    });
    return emitterClass;
}

static id TGMessageImageDustBehaviorWithType(NSString *type)
{
    static Class behaviorClass = Nil;
    static SEL selector = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        behaviorClass = NSClassFromString(@"CAEmitterBehavior");
        selector = NSSelectorFromString(@"emitterBehaviorWithType:");
    });
    if (behaviorClass != Nil && [behaviorClass respondsToSelector:selector])
    {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        return [(id)behaviorClass performSelector:selector withObject:type];
#pragma clang diagnostic pop
    }
    return nil;
}

static id TGMessageImageDustAttractor(NSString *name)
{
    id behavior = TGMessageImageDustBehaviorWithType(@"simpleAttractor");
    [behavior setValue:name forKey:@"name"];
    [behavior setValue:@20.0f forKey:@"falloff"];
    [behavior setValue:@35.0f forKey:@"radius"];
    [behavior setValue:@5.0f forKey:@"stiffness"];
    [behavior setValue:[NSValue valueWithCGPoint:CGPointZero] forKey:@"position"];
    return behavior;
}

static CGImageRef TGMessageImageDustParticleImage(void)
{
    static CGImageRef image = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
        CGContextRef context = CGBitmapContextCreate(NULL, 3, 3, 8, 12, colorSpace, kCGImageAlphaPremultipliedLast);
        if (context != NULL)
        {
            CGContextSetRGBFillColor(context, 1.0f, 1.0f, 1.0f, 1.0f);
            CGContextFillEllipseInRect(context, CGRectMake(0.0f, 0.0f, 3.0f, 3.0f));
            image = CGBitmapContextCreateImage(context);
            CGContextRelease(context);
        }
        CGColorSpaceRelease(colorSpace);
    });
    return image;
}

static NSMutableDictionary *TGMessageImageDustBackgroundCache(void)
{
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        cache = [[NSMutableDictionary alloc] init];
    });
    return cache;
}

static NSMutableDictionary *TGMessageImageDustTextureCache(void)
{
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        cache = [[NSMutableDictionary alloc] init];
    });
    return cache;
}

static UIImage *TGMessageImageDustBackgroundImage(CGSize size, CGFloat cornerRadius)
{
    NSMutableDictionary *cache = TGMessageImageDustBackgroundCache();
    NSString *key = [NSString stringWithFormat:@"%d_%d_%d", (int)size.width, (int)size.height, (int)cornerRadius];
    UIImage *image = cache[key];
    if (image != nil)
        return image;
    if (size.width < 1.0f || size.height < 1.0f)
        return nil;
    
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetRGBFillColor(context, 0.0f, 0.0f, 0.0f, 0.4f);
    CGFloat radius = MIN(MIN(size.width, size.height) * 0.5f, cornerRadius);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.0f, 0.0f, size.width, size.height) cornerRadius:radius];
    CGContextAddPath(context, path.CGPath);
    CGContextFillPath(context);
    image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (image != nil)
    {
        if (cache.count >= 8)
            [cache removeAllObjects];
        cache[key] = image;
    }
    return image;
}

static UIImage *TGMessageImageDustTextureImage(CGSize size, CGFloat cornerRadius, unsigned int index)
{
    NSMutableDictionary *cache = TGMessageImageDustTextureCache();
    NSString *key = [NSString stringWithFormat:@"%d_%d_%d_%u", (int)size.width, (int)size.height, (int)cornerRadius, index];
    UIImage *image = cache[key];
    if (image != nil)
        return image;
    
    CGRect rect = CGRectMake(0.0f, 0.0f, size.width, size.height);
    CGRect insetRect = CGRectInset(rect, 2.5f, 2.5f);
    if (insetRect.size.width < 1.0f || insetRect.size.height < 1.0f)
        return nil;
    
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat radius = MIN(MIN(size.width, size.height) * 0.5f, cornerRadius) - 2.5f;
    if (radius < 0.0f)
        radius = 0.0f;
    int dotCount = (int)(insetRect.size.width * insetRect.size.height / 18.0f);
    if (dotCount >= 1)
    {
        CGFloat radiusSquared = radius * radius;
        uint32_t state = 0x5EED0u + index;
        for (int i = 0; i < dotCount; i++)
        {
            state = state * 1664525u + 1013904223u;
            uint32_t randomX = state >> 8;
            state = state * 1664525u + 1013904223u;
            uint32_t randomY = state >> 8;
            state = state * 1664525u + 1013904223u;
            uint32_t randomSize = state >> 8;
            state = state * 1664525u + 1013904223u;
            uint32_t randomAlpha = state >> 8;
            
            CGFloat x = insetRect.origin.x + randomX / 16777216.0f * insetRect.size.width;
            CGFloat y = insetRect.origin.y + randomY / 16777216.0f * insetRect.size.height;
            CGFloat side = randomSize / 16777216.0f * 0.9f + 0.5f;
            CGFloat alpha = randomAlpha / 16777216.0f * 0.7f + 0.3f;
            
            CGFloat minX = CGRectGetMinX(insetRect) + radius;
            CGFloat maxX = CGRectGetMaxX(insetRect) - radius;
            CGFloat minY = CGRectGetMinY(insetRect) + radius;
            CGFloat maxY = CGRectGetMaxY(insetRect) - radius;
            CGFloat clampedX = MAX(minX, MIN(maxX, x));
            CGFloat clampedY = MAX(minY, MIN(maxY, y));
            CGFloat dx = x - clampedX;
            CGFloat dy = y - clampedY;
            if (dx * dx + dy * dy <= radiusSquared)
            {
                CGContextSetRGBFillColor(context, 1.0f, 1.0f, 1.0f, alpha);
                CGContextFillRect(context, CGRectMake(x - side * 0.5f, y - side * 0.5f, side, side));
            }
        }
    }
    image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (image != nil)
    {
        if (cache.count >= 8)
            [cache removeAllObjects];
        cache[key] = image;
    }
    return image;
}

@implementation TGMessageImageDustView

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.userInteractionEnabled = false;
        self.backgroundColor = [UIColor clearColor];
        
        Class emitterClass = TGMessageImageDustEmitterClass();
        if (emitterClass != Nil)
        {
            id valueOverLife = TGMessageImageDustBehaviorWithType(@"valueOverLife");
            id valueOverLifeScale = TGMessageImageDustBehaviorWithType(@"valueOverLife");
            id attractor0 = TGMessageImageDustAttractor(@"randomAttractor0");
            id attractor1 = TGMessageImageDustAttractor(@"randomAttractor1");
            NSArray *behaviors = nil;
            if (valueOverLife != nil && valueOverLifeScale != nil && attractor0 != nil && attractor1 != nil)
            {
                [valueOverLife setValue:@"color.alpha" forKey:@"keyPath"];
                [valueOverLife setValue:@[@0.0f, @0.0f, @1.0f, @0.0f, @-1.0f] forKey:@"values"];
                [valueOverLife setValue:@1 forKey:@"additive"];
                
                [valueOverLifeScale setValue:@"scale" forKey:@"keyPath"];
                [valueOverLifeScale setValue:@[@0.0f, @0.5f] forKey:@"values"];
                [valueOverLifeScale setValue:@[@0.0f, @0.2f] forKey:@"locations"];
                
                behaviors = @[attractor0, attractor1, valueOverLife, valueOverLifeScale];
            }
            _emitterUsesBehaviors = behaviors != nil;
            
            Class cellClass = NSClassFromString(@"CAEmitterCell");
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            id cellObject = [cellClass performSelector:@selector(emitterCell)];
#pragma clang diagnostic pop
            CAEmitterCell *cell = (CAEmitterCell *)cellObject;
            cell.name = @"dustCell";
            cell.contents = (__bridge id)TGMessageImageDustParticleImage();
            cell.emissionRange = (CGFloat)M_PI * 2.0f;
            cell.scale = 0.5f;
            [cell setValue:@"point" forKey:@"particleType"];
            [cell setValue:@3.0f forKey:@"mass"];
            [cell setValue:@2.0f forKey:@"massRange"];
            if (_emitterUsesBehaviors)
            {
                cell.color = [UIColor colorWithWhite:1.0f alpha:0.0f].CGColor;
                cell.alphaRange = 1.0f;
                cell.lifetime = 8.0f;
                cell.velocityRange = 0.0f;
            }
            else
            {
                cell.color = [UIColor colorWithWhite:1.0f alpha:0.5f].CGColor;
                cell.alphaRange = 0.5f;
                cell.alphaSpeed = -12.8f;
                cell.lifetime = 2.5f;
                cell.lifetimeRange = 1.0f;
                cell.scaleRange = 0.2f;
                cell.velocityRange = 4.0f;
            }
            
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            _emitterLayer = (CAEmitterLayer *)[(id)emitterClass performSelector:@selector(layer)];
#pragma clang diagnostic pop
            _emitterLayer.masksToBounds = YES;
            _emitterLayer.lifetime = 1.0f;
            _emitterLayer.birthRate = 0.0f;
            _emitterLayer.seed = arc4random();
            _emitterLayer.emitterShape = kCAEmitterLayerRectangle;
            _emitterLayer.emitterCells = @[cell];
            if (behaviors != nil)
                [_emitterLayer setValue:behaviors forKey:@"emitterBehaviors"];
            [self.layer addSublayer:_emitterLayer];
        }
        else
        {
            NSMutableArray *textureLayers = [[NSMutableArray alloc] init];
            for (int i = 0; i < 3; i++)
            {
                CALayer *layer = [[CALayer alloc] init];
                [self.layer addSublayer:layer];
                [textureLayers addObject:layer];
            }
            _textureLayers = textureLayers;
        }
    }
    return self;
}

- (void)setCornerRadius:(float)cornerRadius
{
    if (fabsf(_cornerRadius - cornerRadius) > 0.000000119f)
    {
        _cornerRadius = cornerRadius;
        [self setNeedsLayout];
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    
    CGSize size = self.bounds.size;
    if (size.width == _layoutSize.width && size.height == _layoutSize.height && fabsf(_layoutCornerRadius - _cornerRadius) < 0.000000119f)
        return;
    
    _layoutSize = size;
    _layoutCornerRadius = _cornerRadius;
    
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    
    self.layer.contentsScale = TGScreenScaling();
    UIImage *backgroundImage = TGMessageImageDustBackgroundImage(size, _cornerRadius);
    self.layer.contents = (__bridge id)backgroundImage.CGImage;
    
    if (_emitterLayer != nil)
    {
        _emitterLayer.frame = self.bounds;
        CGFloat cornerRadius = MIN(MIN(size.width, size.height) * 0.5f, _cornerRadius);
        _emitterLayer.cornerRadius = cornerRadius;
        _emitterLayer.emitterPosition = CGPointMake(size.width * 0.5f, size.height * 0.5f);
        _emitterLayer.emitterSize = size;
        float density = _emitterUsesBehaviors ? 0.02f : 0.06f;
        float birthRate = fminf(100000.0f, (float)(size.width * size.height) * density);
        [_emitterLayer setValue:@(birthRate) forKeyPath:@"emitterCells.dustCell.birthRate"];
    }
    
    if (_textureLayers.count != 0)
    {
        CGSize textureSize = size;
        for (NSUInteger index = 0; index < _textureLayers.count; index++)
        {
            CALayer *layer = _textureLayers[index];
            layer.frame = self.bounds;
            layer.contentsScale = TGScreenScaling();
            UIImage *textureImage = TGMessageImageDustTextureImage(textureSize, _cornerRadius, (unsigned int)index);
            layer.contents = (__bridge id)textureImage.CGImage;
        }
    }
    
    [CATransaction commit];
    
    if (_textureLayers.count != 0)
    {
        [self stopAnimations];
        if (self.window != nil)
            [self startAnimations];
    }
}

- (void)didMoveToWindow
{
    [super didMoveToWindow];
    if (self.window != nil)
        [self startAnimations];
    else
        [self stopAnimations];
}

- (void)updateAttractors
{
    CGSize size = self.bounds.size;
    CGFloat scale = 1.0f / 16777216.0f;
    CGPoint position0 = CGPointMake(size.width * (arc4random_uniform(0x1000000u) * scale), size.height * (arc4random_uniform(0x1000000u) * scale));
    [_emitterLayer setValue:[NSValue valueWithCGPoint:position0] forKeyPath:@"emitterBehaviors.randomAttractor0.position"];
    CGPoint position1 = CGPointMake(size.width * (arc4random_uniform(0x1000000u) * scale), size.height * (arc4random_uniform(0x1000000u) * scale));
    [_emitterLayer setValue:[NSValue valueWithCGPoint:position1] forKeyPath:@"emitterBehaviors.randomAttractor1.position"];
}

- (void)addTwinkleToLayer:(CALayer *)layer duration:(NSTimeInterval)duration offset:(CGPoint)offset
{
    CABasicAnimation *opacityAnimation = [CABasicAnimation animationWithKeyPath:@"opacity"];
    opacityAnimation.fromValue = @1.0f;
    opacityAnimation.toValue = @0.0f;
    opacityAnimation.duration = duration;
    opacityAnimation.autoreverses = YES;
    opacityAnimation.repeatCount = HUGE_VALF;
    opacityAnimation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [layer addAnimation:opacityAnimation forKey:@"dustOpacity"];
    
    CGPoint position = layer.position;
    CABasicAnimation *positionAnimation = [CABasicAnimation animationWithKeyPath:@"position"];
    positionAnimation.fromValue = [NSValue valueWithCGPoint:position];
    positionAnimation.toValue = [NSValue valueWithCGPoint:CGPointMake(position.x + offset.x, position.y + offset.y)];
    positionAnimation.duration = duration * 1.7;
    positionAnimation.autoreverses = YES;
    positionAnimation.repeatCount = HUGE_VALF;
    positionAnimation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [layer addAnimation:positionAnimation forKey:@"dustDrift"];
}

- (void)startAnimations
{
    if (_emitterLayer == nil)
    {
        if (_textureLayers.count != 3)
            return;
        
        CALayer *layer0 = _textureLayers[0];
        CALayer *layer1 = _textureLayers[1];
        CALayer *layer2 = _textureLayers[2];
        if ([layer0 animationForKey:@"dustOpacity"] == nil)
        {
            [self addTwinkleToLayer:layer0 duration:1.1 offset:CGPointMake(2.0f, -1.0f)];
            [self addTwinkleToLayer:layer1 duration:1.6 offset:CGPointMake(-1.0f, 2.0f)];
            [self addTwinkleToLayer:layer2 duration:2.2 offset:CGPointMake(-2.0f, -1.0f)];
            layer1.timeOffset = 0.7f;
            layer2.timeOffset = 1.5f;
        }
        return;
    }
    
    if (_emitterLayer.birthRate <= 0.000000119f)
    {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        CFTimeInterval currentTime = [self.layer convertTime:CACurrentMediaTime() fromLayer:nil];
        _emitterLayer.beginTime = currentTime;
        _emitterLayer.birthRate = 1.0f;
        if (_emitterUsesBehaviors)
            [self updateAttractors];
        [CATransaction commit];
        
        if (_emitterUsesBehaviors)
        {
            _attractorTimer = [NSTimer timerWithTimeInterval:1.0 target:self selector:@selector(updateAttractors) userInfo:nil repeats:YES];
            [[NSRunLoop mainRunLoop] addTimer:_attractorTimer forMode:NSRunLoopCommonModes];
        }
    }
}

- (void)stopAnimations
{
    if (_emitterLayer != nil)
    {
        [_attractorTimer invalidate];
        _attractorTimer = nil;
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        _emitterLayer.birthRate = 0.0f;
        [CATransaction commit];
    }
    else
    {
        for (CALayer *layer in _textureLayers)
            [layer removeAllAnimations];
    }
}

@end
