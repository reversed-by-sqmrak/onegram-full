#import <UIKit/UIKit.h>

@class TGVoiceBlobView;
@class TGVoiceChatAnimationView;

@interface TGVoiceChatActionButton : UIView

@property (nonatomic, readonly) int state;
@property (nonatomic) bool pressing;
@property (nonatomic, readonly) bool wasActiveWhenPressed;
@property (nonatomic, copy) void (^colorsUpdated)(UIColor *normalColor, UIColor *activeColor);

- (instancetype)initWithFrame:(CGRect)frame;
- (NSArray *)colorsForGradientType:(int)type;
- (UIImage *)gradientImageForType:(int)type;
- (CALayer *)createGradientLayerWithType:(int)type;
- (CGRect)areaRect;
- (CGPoint)gradientPositionForStartPoint:(CGPoint)startPoint;
- (void)setupGradientAnimations;
- (void)addAnimation:(CAAnimation *)animation toLayer:(CALayer *)layer forKey:(NSString *)key completion:(void (^)(void))completion;
- (CABasicAnimation *)animationWithKeyPath:(NSString *)keyPath from:(id)from to:(id)to duration:(double)duration timing:(NSString *)timing;
- (CABasicAnimation *)springScaleAnimationFrom:(float)from to:(float)to duration:(double)duration;
- (float)presentationScaleOfLayer:(CALayer *)layer fallback:(float)fallback;
- (void)setupProgressAnimations;
- (void)updateGlowScale:(NSNumber *)scale;
- (void)updateGlowAndGradientWithType:(int)type previousType:(NSNumber *)previousType animated:(bool)animated;
- (void)setLayer:(CALayer *)layer hidden:(bool)hidden;
- (void)showBlobWithSpringFrom:(float)from duration:(double)duration;
- (void)hideBlobAnimatedWithGeneration:(int)generation;
- (void)playMuteAnimation;
- (void)playDeactivationAnimation;
- (void)playActivationAnimation:(bool)active;
- (void)playConnectionAnimationWithType:(int)type completion:(void (^)(void))completion;
- (void)updateAnimations;
- (void)updateBackgroundState:(int)state animated:(bool)animated;
- (void)enqueueIconState:(int)state;
- (void)playRandomHandAnimation;
- (void)setState:(int)state title:(NSString *)title subtitle:(NSString *)subtitle animated:(bool)animated;
- (void)crossfadeLabel:(UILabel *)label text:(NSString *)text;
- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle animated:(bool)animated;
- (void)layoutLabels;
- (void)updateLevel:(float)level;
- (void)setPressing:(bool)pressing;
- (bool)isPointInsideButton:(CGPoint)point;
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event;
- (void)didMoveToWindow;
- (void)layoutSubviews;

@end
