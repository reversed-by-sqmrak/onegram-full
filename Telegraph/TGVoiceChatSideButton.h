#import <UIKit/UIKit.h>

@interface TGVoiceChatSideButton : UIButton

- (instancetype)initWithFrame:(CGRect)frame;
- (void)setFillColor:(UIColor *)fillColor icon:(int)icon text:(NSString *)text animated:(bool)animated;
- (void)setHighlighted:(BOOL)highlighted;
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event;
- (void)layoutSubviews;

@end
