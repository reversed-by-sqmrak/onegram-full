#import "OGPluginWebAuth.h"

#if OG_PLUGINS_AVAILABLE

#import "OGPluginWebAuthController.h"

OGPluginWebAuthController *OGPluginWebAuthCurrentController = nil;

@implementation OGPluginWebAuth

+ (UIViewController *)presenter
{
    UIViewController *controller = [UIApplication sharedApplication].keyWindow.rootViewController;
    while (controller.presentedViewController != nil)
        controller = controller.presentedViewController;
    return controller;
}

+ (void)openURL:(NSString *)url callbackPrefix:(NSString *)callbackPrefix identifier:(NSString *)identifier completion:(void (^)(NSString *result, NSString *error))completion
{
    [self openURL:url callbackPrefix:callbackPrefix identifier:identifier service:nil completion:completion];
}

+ (void)openURL:(NSString *)url callbackPrefix:(NSString *)callbackPrefix identifier:(NSString *)identifier service:(NSString *)service completion:(void (^)(NSString *result, NSString *error))completion
{
    if (OGPluginWebAuthCurrentController != nil)
    {
        if (completion != nil)
            completion(nil, @"busy");
        return;
    }
    NSURL *initialURL = [NSURL URLWithString:url];
    NSURL *callbackURL = [NSURL URLWithString:callbackPrefix];
    if (![[initialURL.scheme lowercaseString] isEqualToString:@"https"] || callbackURL.scheme.length == 0 || callbackURL.host.length == 0)
    {
        if (completion != nil)
            completion(nil, @"invalid_url");
        return;
    }
    UIViewController *presenter = [self presenter];
    if (presenter == nil)
    {
        if (completion != nil)
            completion(nil, @"no_window");
        return;
    }
    OGPluginWebAuthController *controller = [[OGPluginWebAuthController alloc] init];
    controller.initialURL = initialURL;
    controller.callbackPrefix = callbackPrefix;
    controller.service = service;
    controller.identifier = identifier;
    controller.completion = completion;
    OGPluginWebAuthCurrentController = controller;
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
    [presenter presentModalViewController:navigation animated:true];
}

+ (void)openCookieService:(NSString *)service identifier:(NSString *)identifier completion:(void (^)(NSString *result, NSString *error))completion
{
    if ([service isEqualToString:@"spotify"])
    {
        [self openURL:@"https://open.spotify.com/" callbackPrefix:@"https://onegram.invalid/oauth-complete" identifier:identifier service:service completion:completion];
        return;
    }
    if ([service isEqualToString:@"soundcloud"])
    {
        [self openURL:@"https://soundcloud.com/signin" callbackPrefix:@"https://onegram.invalid/oauth-complete" identifier:identifier service:service completion:completion];
        return;
    }
    if (completion != nil)
        completion(nil, @"invalid_service");
}

+ (void)cancelIdentifier:(NSString *)identifier
{
    OGPluginWebAuthController *controller = OGPluginWebAuthCurrentController;
    if (controller != nil && [controller.identifier isEqualToString:identifier])
        [controller finish:nil error:@"cancelled"];
}

@end

#endif
