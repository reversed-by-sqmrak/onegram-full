#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGProfileEditTopBar : UIView

- (void)layoutSubviews;
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event;

@end

#endif
