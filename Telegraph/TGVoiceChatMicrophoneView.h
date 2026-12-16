#import <UIKit/UIKit.h>

@interface TGVoiceChatMicrophoneView : UIView

- (instancetype)initWithFrame:(CGRect)frame;
- (void)dealloc;
- (void)setMuted:(bool)muted color:(UIColor *)color animated:(bool)animated;
- (void)timerEvent;
- (void)drawRect:(CGRect)rect;

@end
