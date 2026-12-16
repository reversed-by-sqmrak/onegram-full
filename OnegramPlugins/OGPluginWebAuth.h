#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginWebAuth : NSObject

+ (UIViewController *)presenter;
+ (void)openURL:(NSString *)url callbackPrefix:(NSString *)callbackPrefix identifier:(NSString *)identifier completion:(void (^)(NSString *result, NSString *error))completion;
+ (void)openURL:(NSString *)url callbackPrefix:(NSString *)callbackPrefix identifier:(NSString *)identifier service:(NSString *)service completion:(void (^)(NSString *result, NSString *error))completion;
+ (void)openCookieService:(NSString *)service identifier:(NSString *)identifier completion:(void (^)(NSString *result, NSString *error))completion;
+ (void)cancelIdentifier:(NSString *)identifier;

@end

#endif
