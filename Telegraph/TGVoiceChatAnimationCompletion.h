#import <QuartzCore/QuartzCore.h>

@interface TGVoiceChatAnimationCompletion : NSObject

- (instancetype)initWithCompletion:(void (^)(void))completion;
- (void)animationDidStop:(CAAnimation *)animation finished:(BOOL)finished;

@end
