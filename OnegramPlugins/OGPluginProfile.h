#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginProfile : NSObject

+ (BOOL)isSectionHidden:(NSString *)section forController:(UIViewController *)controller;
+ (void)prepareRowsForController:(UIViewController *)controller;
+ (void)applyRows:(NSArray *)rows order:(NSArray *)order hiddenSections:(NSArray *)hiddenSections toController:(UIViewController *)controller;
+ (void)refreshRowsForController:(UIViewController *)controller;
+ (void)resetController:(UIViewController *)controller;
+ (void)resetDecorationForController:(UIViewController *)controller;
+ (void)applyAvatarFrameView:(UIView *)frameView nameEmojiView:(UIView *)emojiView nameColor:(UIColor *)nameColor gradient:(NSArray *)gradient toController:(UIViewController *)controller;
+ (void)applyStyle:(NSDictionary *)style toController:(UIViewController *)controller;
+ (UIView *)cardViewForPeer:(int64_t)peerId;
+ (void)applyFields:(NSDictionary *)fields buttons:(NSArray *)buttons toController:(UIViewController *)controller;

@end

#endif
