#import "TGVoiceBlobView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../OnegramRuntime/OGDeviceTier.h"
#import "TGVoiceBlobShape.h"

@interface TGVoiceBlobView () {
    TGVoiceBlobShape *_smallBlob;
    TGVoiceBlobShape *_mediumBlob;
    TGVoiceBlobShape *_bigBlob;
    float _maxLevel;
    float _mediumAlpha;
    float _bigAlpha;
    float _audioLevel;
    NSTimer *_levelTimer;
    bool _isAnimating;
    void (^_scaleUpdated)(float);
    float _presentationAudioLevel;
}

@end

@implementation TGVoiceBlobView

+ (bool)morphingEnabled
{
    static bool enabled = false;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        enabled = OGDeviceTierCurrent() != OGDeviceTierLow;
    });
    return enabled;
}

- (instancetype)initWithFrame:(CGRect)frame maxLevel:(float)maxLevel smallBlobRange:(TGVoiceBlobRange)smallBlobRange mediumBlobRange:(TGVoiceBlobRange)mediumBlobRange bigBlobRange:(TGVoiceBlobRange)bigBlobRange mediumAlpha:(float)mediumAlpha bigAlpha:(float)bigAlpha
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.userInteractionEnabled = false;
        _maxLevel = maxLevel;
        _mediumAlpha = mediumAlpha;
        _bigAlpha = bigAlpha;

        _smallBlob = [[TGVoiceBlobShape alloc] initWithPointsCount:8 minRandomness:0.1f maxRandomness:0.5f minSpeed:0.2f maxSpeed:0.6f minScale:smallBlobRange.min maxScale:smallBlobRange.max isCircle:true];
        _mediumBlob = [[TGVoiceBlobShape alloc] initWithPointsCount:8 minRandomness:1.0f maxRandomness:1.0f minSpeed:0.9f maxSpeed:4.0f minScale:mediumBlobRange.min maxScale:mediumBlobRange.max isCircle:false];
        _bigBlob = [[TGVoiceBlobShape alloc] initWithPointsCount:8 minRandomness:1.0f maxRandomness:1.0f minSpeed:0.9f maxSpeed:4.0f minScale:bigBlobRange.min maxScale:bigBlobRange.max isCircle:false];

        [self.layer addSublayer:_bigBlob.layer];
        [self.layer addSublayer:_mediumBlob.layer];
        if (smallBlobRange.max > 0.0f)
            [self.layer addSublayer:_smallBlob.layer];
    }
    return self;
}

- (void)dealloc
{
    [_levelTimer invalidate];
    [_smallBlob stopAnimating];
    [_mediumBlob stopAnimating];
    [_bigBlob stopAnimating];
}

- (void)setColor:(UIColor *)color animated:(bool)animated
{
    NSArray *blobs = @[_smallBlob, _mediumBlob, _bigBlob];
    NSArray *alphas = @[@1.0, @(_mediumAlpha), @(_bigAlpha)];
    for (NSUInteger i = 0; i < blobs.count; i++)
    {
        CAShapeLayer *layer = ((TGVoiceBlobShape *)blobs[i]).layer;
        CGColorRef previousColor = layer.fillColor;
        CGFloat alpha = CGColorGetAlpha(color.CGColor) * [alphas[i] doubleValue];
        UIColor *colorWithAlpha = [color colorWithAlphaComponent:alpha];
        if (previousColor != NULL && animated)
        {
            CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"fillColor"];
            animation.fromValue = (__bridge id)previousColor;
            animation.toValue = (__bridge id)colorWithAlpha.CGColor;
            animation.duration = 0.3;
            [layer addAnimation:animation forKey:@"fillColor"];
        }
        [CATransaction begin];
        [CATransaction setDisableActions:true];
        layer.fillColor = colorWithAlpha.CGColor;
        [CATransaction commit];
    }
}

- (void)updateLevel:(float)level immediately:(bool)immediately
{
    float ratio = level / _maxLevel;
    if (ratio < 0.0f)
        ratio = 0.0f;
    if (ratio > 1.0f)
        ratio = 1.0f;
    [_smallBlob updateSpeedLevel:ratio];
    [_mediumBlob updateSpeedLevel:ratio];
    [_bigBlob updateSpeedLevel:ratio];
    _audioLevel = ratio;
    if (immediately)
    {
        _presentationAudioLevel = ratio;
        [self applyPresentationLevel];
    }
}

- (void)applyPresentationLevel
{
    [_smallBlob setLevel:_presentationAudioLevel];
    [_mediumBlob setLevel:_presentationAudioLevel];
    [_bigBlob setLevel:_presentationAudioLevel];
    if (_scaleUpdated != nil)
        _scaleUpdated(_presentationAudioLevel);
}

- (void)levelTimerEvent
{
    _presentationAudioLevel = _presentationAudioLevel * 0.81f + _audioLevel * 0.19f;
    [self applyPresentationLevel];
}

- (void)animateScaleOfLayer:(CALayer *)layer from:(float)from to:(float)to duration:(double)duration
{
    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"sublayerTransform.scale"];
    animation.fromValue = @(from);
    animation.toValue = @(to);
    animation.duration = duration;
    animation.removedOnCompletion = false;
    animation.fillMode = kCAFillModeForwards;
    [layer addAnimation:animation forKey:@"blobScale"];
}

- (void)startAnimating:(bool)immediately
{
    if (_isAnimating)
        return;
    _isAnimating = true;
    if (immediately)
        [self.layer removeAnimationForKey:@"blobScale"];
    else
        [self animateScaleOfLayer:self.layer from:0.75f to:1.0f duration:0.35];
    [self updateBlobsState];
    if (_levelTimer == nil)
        _levelTimer = [TGTimerTarget scheduledMainThreadTimerWithTarget:self action:@selector(levelTimerEvent) interval:1.0 / 30.0 repeat:true runLoopModes:NSRunLoopCommonModes];
}

- (void)stopAnimatingWithDuration:(double)duration
{
    if (!_isAnimating)
        return;
    _isAnimating = false;
    [self animateScaleOfLayer:self.layer from:1.0f to:0.75f duration:duration];
    [self updateBlobsState];
    [_levelTimer invalidate];
    _levelTimer = nil;
}

- (void)updateBlobsState
{
    bool animating = _isAnimating && self.bounds.size.width > 0.0f;
    if (animating)
    {
        [_mediumBlob startAnimating];
        [_bigBlob startAnimating];
    }
    else
    {
        [_mediumBlob stopAnimating];
        [_bigBlob stopAnimating];
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGRect bounds = self.bounds;
    CGPoint center = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));
    [CATransaction begin];
    [CATransaction setDisableActions:true];
    NSArray *blobs = @[_smallBlob, _mediumBlob, _bigBlob];
    for (TGVoiceBlobShape *blob in blobs)
    {
        [blob setSize:bounds.size];
        blob.layer.position = center;
    }
    [CATransaction commit];
    [self updateBlobsState];
}

@end
