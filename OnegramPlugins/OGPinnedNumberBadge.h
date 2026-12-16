#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPinnedNumberBadge : UIView

- (instancetype)initWithNumber:(int)number minimumScale:(float)minimumScale;
- (void)layoutSubviews;

@end

#endif
