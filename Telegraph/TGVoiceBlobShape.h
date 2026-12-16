#import <QuartzCore/QuartzCore.h>

@interface TGVoiceBlobShape : NSObject

@property (nonatomic, strong, readonly) CAShapeLayer *layer;
@property (nonatomic) float level;

- (instancetype)initWithPointsCount:(int)pointsCount minRandomness:(float)minRandomness maxRandomness:(float)maxRandomness minSpeed:(float)minSpeed maxSpeed:(float)maxSpeed minScale:(float)minScale maxScale:(float)maxScale isCircle:(bool)isCircle;
- (void)setSize:(CGSize)size;
- (void)updateSpeedLevel:(float)speedLevel;
- (CGPathRef)createNextPath;
- (void)startAnimating;
- (void)stopAnimating;
- (void)animateToNewShape;
- (void)animationDidStop:(CAAnimation *)animation finished:(BOOL)finished;

@end
