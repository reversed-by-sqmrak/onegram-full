#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginManager : NSObject

+ (OGPluginManager *)sharedManager;

- (bool)shouldStartAtLaunch;
- (bool)isRuntimeReady;
- (void)ensureStarted:(void (^)(NSError *error))completion;
- (void)callFunction:(NSString *)function arguments:(NSArray *)arguments completion:(void (^)(id result, NSError *error))completion;
- (void)firstDialogFrame:(NSNotification *)notification;
- (bool)viewIsScrolling:(UIView *)view;
- (void)checkLaunchIdleAfter:(double)delay;
- (void)startAtLaunch;
- (void)pluginsEvent:(NSNotification *)notification;

@end

#endif
