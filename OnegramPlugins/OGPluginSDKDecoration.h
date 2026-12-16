#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginSDKDecoration : NSObject

+ (void)installDialogBindings;
+ (void)setPlayerTheme:(id)theme forTrack:(id)track;
+ (id)playerThemeForTrack:(id)track;
+ (UIView *)sceneViewWithDescription:(id)description;
+ (void)resetMessage:(id)message controller:(UIViewController *)controller;
+ (void)baseMessageStateDidChange:(id)message controller:(UIViewController *)controller;
+ (void)reapplyMessage:(id)message controller:(UIViewController *)controller;
+ (void)applyMessage:(id)message toCell:(UIView *)cell controller:(UIViewController *)controller;
+ (void)resetDialog:(id)dialog;
+ (void)applyDialog:(id)dialog toCell:(UIView *)cell;
+ (void)resetProfile:(id)profile;
+ (void)applyProfile:(id)profile toController:(UIViewController *)controller;
+ (void)updateProfile:(id)profile toController:(UIViewController *)controller;

@end

#endif
