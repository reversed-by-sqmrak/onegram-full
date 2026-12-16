#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginWebAuthController : UIViewController <UIWebViewDelegate>

@property (nonatomic, strong) UIWebView *browser;
@property (nonatomic, strong) NSURL *initialURL;
@property (nonatomic, copy) NSString *callbackPrefix;
@property (nonatomic, copy) NSString *service;
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) void (^completion)(NSString *result, NSString *error);
@property (nonatomic) BOOL completed;

- (void)finish:(NSString *)result error:(NSString *)error;

@end

#endif
