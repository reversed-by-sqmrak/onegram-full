#import <UIKit/UIKit.h>

typedef struct {
    float min;
    float max;
} TGVoiceBlobRange;

@interface TGVoiceBlobView : UIView

@property (nonatomic, readonly) float presentationAudioLevel;
@property (nonatomic, readonly) bool isAnimating;
@property (nonatomic, copy) void (^scaleUpdated)(float);

+ (bool)morphingEnabled;
- (void)dealloc;

- (instancetype)initWithFrame:(CGRect)frame maxLevel:(float)maxLevel smallBlobRange:(TGVoiceBlobRange)smallBlobRange mediumBlobRange:(TGVoiceBlobRange)mediumBlobRange bigBlobRange:(TGVoiceBlobRange)bigBlobRange mediumAlpha:(float)mediumAlpha bigAlpha:(float)bigAlpha;
- (void)setColor:(UIColor *)color animated:(bool)animated;
- (void)updateLevel:(float)level immediately:(bool)immediately;
- (void)applyPresentationLevel;
- (void)levelTimerEvent;
- (void)animateScaleOfLayer:(CALayer *)layer from:(float)from to:(float)to duration:(double)duration;
- (void)startAnimating:(bool)immediately;
- (void)stopAnimatingWithDuration:(double)duration;
- (void)updateBlobsState;
- (void)layoutSubviews;

@end
