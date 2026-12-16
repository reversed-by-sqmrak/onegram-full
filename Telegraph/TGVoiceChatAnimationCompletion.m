#import "TGVoiceChatAnimationCompletion.h"

@interface TGVoiceChatAnimationCompletion () {
    void (^_completion)(void);
}

@end

@implementation TGVoiceChatAnimationCompletion

- (instancetype)initWithCompletion:(void (^)(void))completion
{
    self = [super init];
    if (self != nil)
        _completion = [completion copy];
    return self;
}

- (void)animationDidStop:(CAAnimation *)animation finished:(BOOL)finished
{
    (void)animation;
    (void)finished;

    void (^completion)(void) = _completion;
    _completion = nil;
    if (completion != nil)
        completion();
}

@end
