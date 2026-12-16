#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGProfileSectionPanel : UIView

@property (nonatomic) float radius;
@property (nonatomic) NSUInteger corners;

- (void)layoutSubviews;

@end

#endif
