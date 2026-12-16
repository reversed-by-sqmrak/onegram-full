#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginSDKInput : NSObject

+ (void)updateButtons:(NSArray *)buttons controller:(UIViewController *)controller;

@end

#endif
