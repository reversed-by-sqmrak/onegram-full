#import "TGVoiceBlobShape.h"

#import "TGVoiceBlobView.h"

@interface TGVoiceBlobShape () {
    int _pointsCount;
    float _smoothness;
    float _minRandomness;
    float _maxRandomness;
    float _minSpeed;
    float _maxSpeed;
    float _minScale;
    float _maxScale;
    bool _isCircle;
    float _speedLevel;
    CGSize _size;
    bool _animating;
    CAShapeLayer *_layer;
    float _level;
}

@end

@implementation TGVoiceBlobShape

- (instancetype)initWithPointsCount:(int)pointsCount minRandomness:(float)minRandomness maxRandomness:(float)maxRandomness minSpeed:(float)minSpeed maxSpeed:(float)maxSpeed minScale:(float)minScale maxScale:(float)maxScale isCircle:(bool)isCircle
{
    self = [super init];
    if (self != nil)
    {
        if (pointsCount > 16)
            pointsCount = 16;
        _pointsCount = pointsCount;
        _minRandomness = minRandomness;
        _maxRandomness = maxRandomness;
        _minSpeed = minSpeed;
        _maxSpeed = maxSpeed;
        _minScale = minScale;
        _maxScale = maxScale;
        _isCircle = isCircle;

        float step = 2.0f * (float)M_PI / (float)pointsCount;
        _smoothness = (tanf(step * 0.25f) * 1.3333334f) / sinf(step * 0.5f) * 0.5f;

        _layer = [[CAShapeLayer alloc] init];
        _layer.strokeColor = nil;
        _layer.transform = CATransform3DMakeScale(minScale, minScale, 1.0f);
    }
    return self;
}

- (void)setLevel:(float)level
{
    if (fabsf(level - _level) <= 0.01f)
        return;
    _level = level;
    float scale = _minScale + (_maxScale - _minScale) * level;
    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _layer.transform = CATransform3DMakeScale(scale, scale, 1.0f);
    [CATransaction commit];
}

- (void)setSize:(CGSize)size
{
    if (size.width == _size.width && size.height == _size.height)
        return;
    _size = size;
    [CATransaction begin];
    [CATransaction setDisableActions:true];
    CGRect bounds = CGRectMake(-size.width * 0.5f, -size.height * 0.5f, size.width, size.height);
    _layer.bounds = bounds;
    if (_isCircle || ![TGVoiceBlobView morphingEnabled])
    {
        CGMutablePathRef path = CGPathCreateMutable();
        CGPathAddEllipseInRect(path, NULL, bounds);
        _layer.path = path;
        CGPathRelease(path);
    }
    else
    {
        _layer.path = NULL;
    }
    [CATransaction commit];
}

- (void)updateSpeedLevel:(float)speedLevel
{
    if (_speedLevel < speedLevel)
        _speedLevel = speedLevel;
}

- (CGPathRef)createNextPath
{
    int pointsCount = _pointsCount;
    float step = 2.0f * (float)M_PI / (float)pointsCount;
    float baseRadius = (_minRandomness + (_maxRandomness - _minRandomness) * _speedLevel) / 10.0f;
    float randomAngle = step * (float)arc4random_uniform(100);
    float radiusBase = 1.0f / (baseRadius + 1.0f);
    float angleRange = step * 0.1f;
    float centerAngle = angleRange * 0.5f;

    CGPoint points[32];
    if (pointsCount >= 1)
    {
        for (int i = 0; i < pointsCount; i++)
        {
            uint32_t randomPoint = arc4random_uniform(1000);
            uint32_t randomStep = arc4random_uniform(100);
            float innerOffset = (angleRange * (float)randomStep / 100.0f - centerAngle) * step * 0.1f;
            float angle = (randomAngle + (float)i * (step + innerOffset)) / 100.0f;
            float radius = (radiusBase + (1.0f - radiusBase) * ((float)randomPoint / 1000.0f)) * 0.5f;
            points[i] = CGPointMake(sinf(angle) * radius * _size.width, cosf(angle) * radius * _size.height);
        }
    }

    CGMutablePathRef path = CGPathCreateMutable();
    if (pointsCount != 0)
    {
        if (pointsCount < 1)
        {
            CGPathMoveToPoint(path, NULL, points[0].x, points[0].y);
        }
        else
        {
            CGPoint outControls[32];
            CGPoint inControls[32];
            for (int i = 0; i < pointsCount; i++)
            {
                int nextIndex = (i + 1 == pointsCount) ? 0 : i + 1;
                int prevIndex = (pointsCount + i - 1) % pointsCount;
                CGPoint current = points[i];
                CGPoint next = points[nextIndex];
                CGPoint previous = points[prevIndex];
                float angle = atan2f(previous.y - next.y, next.x - previous.x);
                float direction = angle < 0.0f ? fabsf(angle) : (float)M_PI - angle;
                float distanceToNext = hypotf(current.x - next.x, current.y - next.y);
                float distanceToPrevious = hypotf(current.x - previous.x, current.y - previous.y);
                float dx = cosf(direction);
                float dy = sinf(direction);
                outControls[i] = CGPointMake(current.x + _smoothness * distanceToNext * dx, current.y + _smoothness * distanceToNext * dy);
                inControls[i] = CGPointMake(current.x - _smoothness * distanceToPrevious * dx, current.y - _smoothness * distanceToPrevious * dy);
            }
            CGPathMoveToPoint(path, NULL, points[0].x, points[0].y);
            for (int i = 0; i < pointsCount; i++)
            {
                int nextIndex = (i + 1 == pointsCount) ? 0 : i + 1;
                CGPathAddCurveToPoint(path, NULL, outControls[i].x, outControls[i].y, inControls[nextIndex].x, inControls[nextIndex].y, points[nextIndex].x, points[nextIndex].y);
            }
        }
        CGPathCloseSubpath(path);
    }
    return path;
}

- (void)startAnimating
{
    if (!_animating && !_isCircle && [TGVoiceBlobView morphingEnabled] && _size.width > 0.0f)
    {
        _animating = true;
        [self animateToNewShape];
    }
}

- (void)stopAnimating
{
    _animating = false;
    [_layer removeAnimationForKey:@"path"];
}

- (void)animateToNewShape
{
    if (!_animating)
        return;

    if (_layer.path == NULL)
    {
        CGPathRef path = [self createNextPath];
        _layer.path = path;
        CGPathRelease(path);
    }

    CGPathRef nextPath = [self createNextPath];
    CGPathRef fromPath = _layer.path;
    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"path"];
    animation.fromValue = (__bridge id)fromPath;
    animation.toValue = (__bridge id)nextPath;
    animation.duration = 1.0f / (_minSpeed + (_maxSpeed - _minSpeed) * _speedLevel);
    animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    animation.removedOnCompletion = false;
    animation.fillMode = kCAFillModeForwards;
    animation.delegate = self;

    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _layer.path = nextPath;
    [CATransaction commit];
    CGPathRelease(nextPath);

    [_layer addAnimation:animation forKey:@"path"];
    _speedLevel = 0.0f;
}

- (void)animationDidStop:(CAAnimation *)animation finished:(BOOL)finished
{
    (void)animation;
    if (finished && _animating)
        [self animateToNewShape];
}

@end
