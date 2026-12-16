#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginGuideFocus : NSObject

+ (UIView *)matchIdentifier:(NSString *)identifier inView:(UIView *)view;
+ (NSDictionary *)rectForIdentifier:(NSString *)identifier;
+ (BOOL)highlightIdentifier:(NSString *)identifier;
+ (void)clear;

@end

#endif
