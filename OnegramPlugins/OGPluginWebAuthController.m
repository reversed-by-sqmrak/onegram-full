#import "OGPluginWebAuthController.h"

#if OG_PLUGINS_AVAILABLE

extern OGPluginWebAuthController *OGPluginWebAuthCurrentController;

@interface OGPluginWebAuthController ()
{
    UIWebView *_browser;
    NSString *_callbackPrefix;
    NSString *_service;
    NSString *_identifier;
    NSURL *_initialURL;
    void (^_completion)(NSString *result, NSString *error);
    BOOL _completed;
}

@end

@implementation OGPluginWebAuthController

- (void)loadView
{
    UIView *root = [[UIView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    root.backgroundColor = [UIColor whiteColor];
    self.view = root;
    self.browser = [[UIWebView alloc] initWithFrame:root.bounds];
    self.browser.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.browser.scalesPageToFit = true;
    self.browser.delegate = self;
    [root addSubview:self.browser];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = self.service.length != 0 ? self.service : @"Sign in";
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancel)];
    if (self.service.length != 0)
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Connect" style:UIBarButtonItemStyleDone target:self action:@selector(connect)];
    NSURLRequest *request = [NSURLRequest requestWithURL:self.initialURL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:30.0];
    [self.browser loadRequest:request];
}

- (void)viewDidDisappear:(BOOL)animated
{
    [super viewDidDisappear:animated];
    if (self.parentViewController != nil)
        return;
    UIViewController *presenting = [self respondsToSelector:@selector(presentingViewController)] ? self.presentingViewController : nil;
    if (presenting != nil)
        return;
    if (!self.completed)
        [self finish:nil error:@"cancelled"];
}

- (void)cancel
{
    [self finish:nil error:@"cancelled"];
}

- (NSString *)cookie
{
    bool spotify = [self.service isEqualToString:@"spotify"];
    NSString *key = spotify ? @"sp_dc" : @"oauth_token";
    NSArray *urls = spotify ? @[@"https://open.spotify.com/"] : @[@"https://soundcloud.com/", @"https://www.soundcloud.com/", @"https://secure.soundcloud.com/", @"https://m.soundcloud.com/"];
    NSHTTPCookieStorage *storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
    for (NSString *url in urls)
    {
        for (NSHTTPCookie *cookie in [storage cookiesForURL:[NSURL URLWithString:url]])
        {
            if (![cookie.name isEqualToString:key])
                continue;
            NSString *value = cookie.value;
            if (value.length == 0 || value.length > 0x2000)
                continue;
            return value;
        }
    }
    return nil;
}

- (void)connect
{
    NSString *cookie = [self cookie];
    if (cookie.length != 0)
    {
        [self finish:cookie error:nil];
        return;
    }
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Sign in" message:@"The service has not created a valid session yet." delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
    [alert show];
}

- (BOOL)matches:(NSString *)url
{
    if (self.callbackPrefix.length == 0 || ![url hasPrefix:self.callbackPrefix])
        return false;
    NSURL *candidate = [NSURL URLWithString:url];
    NSURL *expected = [NSURL URLWithString:self.callbackPrefix];
    if (![[candidate.scheme lowercaseString] isEqualToString:[expected.scheme lowercaseString]])
        return false;
    if (![[candidate.host lowercaseString] isEqualToString:[expected.host lowercaseString]])
        return false;
    if (candidate.port != nil)
        return expected.port != nil && [candidate.port isEqualToNumber:expected.port];
    return expected.port == nil;
}

- (BOOL)webView:(UIWebView *)webView shouldStartLoadWithRequest:(NSURLRequest *)request navigationType:(UIWebViewNavigationType)navigationType
{
    NSString *url = request.URL.absoluteString;
    if ([self matches:url])
    {
        [self finish:url error:nil];
        return false;
    }
    return true;
}

- (void)webViewDidFinishLoad:(UIWebView *)webView
{
    NSString *url = [webView stringByEvaluatingJavaScriptFromString:@"window.location.href"];
    if ([self matches:url])
        [self finish:url error:nil];
}

- (void)finish:(NSString *)result error:(NSString *)error
{
    if (self.completed)
        return;
    self.completed = true;
    self.browser.delegate = nil;
    [self.browser stopLoading];
    void (^completion)(NSString *, NSString *) = self.completion;
    self.completion = nil;
    if (OGPluginWebAuthCurrentController == self)
        OGPluginWebAuthCurrentController = nil;
    [self.navigationController dismissModalViewControllerAnimated:true];
    if (completion != nil)
        completion(result, error);
}

- (void)dealloc
{
    self.browser.delegate = nil;
}

@end

#endif
