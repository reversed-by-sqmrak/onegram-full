#import "OGPluginManager.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

#import "OGPythonBridge.h"
#import "OGPythonRuntime.h"
#import "OGPluginNotifications.h"
#import "OGPluginHost.h"
#import "../OnegramRuntime/OGDiagnosticsLogging.h"

@interface OGPluginManager ()
{
    bool _launchEventPending;
    bool _launchStartRequested;
    bool _runtimeReady;
    bool _firstDialogFrameObserved;
    double _firstDialogFrameTimestamp;
}

@end

@implementation OGPluginManager

+ (void)load
{
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    OGPluginManager *manager = [self sharedManager];
    [center addObserver:manager selector:@selector(applicationDidFinishLaunching:) name:UIApplicationDidFinishLaunchingNotification object:nil];
    [center addObserver:manager selector:@selector(firstDialogFrame:) name:OGDiagnosticsFirstDialogFrameNotification object:nil];
    [center addObserver:manager selector:@selector(pluginsEvent:) name:OGPluginsEventNotification object:nil];
}

+ (OGPluginManager *)sharedManager
{
    static OGPluginManager *manager = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        manager = [[OGPluginManager alloc] init];
    });
    return manager;
}

- (void)applicationDidFinishLaunching:(NSNotification *)__unused notification
{
    [OGPluginNotifications sharedInstance];
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(applicationDidEnterBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [center addObserver:self selector:@selector(applicationWillEnterForeground:) name:UIApplicationWillEnterForegroundNotification object:nil];
    [center addObserver:self selector:@selector(applicationWillTerminate:) name:UIApplicationWillTerminateNotification object:nil];
    [center addObserver:self selector:@selector(applicationDidReceiveMemoryWarning:) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^
    {
        if (!self->_firstDialogFrameObserved)
            [self startAtLaunch];
    });
}

- (void)firstDialogFrame:(NSNotification *)__unused notification
{
    if (!self->_firstDialogFrameObserved)
    {
        self->_firstDialogFrameObserved = true;
        self->_firstDialogFrameTimestamp = CFAbsoluteTimeGetCurrent();
        [self checkLaunchIdleAfter:2.0];
    }
}

- (bool)viewIsScrolling:(UIView *)view
{
    if ([view isKindOfClass:[UIScrollView class]])
    {
        UIScrollView *scrollView = (UIScrollView *)view;
        if (scrollView.isDragging || scrollView.isDecelerating || scrollView.isTracking)
            return true;
    }
    for (UIView *subview in view.subviews)
    {
        if (!subview.hidden && [self viewIsScrolling:subview])
            return true;
    }
    return false;
}

- (void)checkLaunchIdleAfter:(double)delay
{
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^
    {
        if (self->_launchStartRequested)
            return;
        UIWindow *window = [UIApplication sharedApplication].keyWindow;
        double elapsed = CFAbsoluteTimeGetCurrent() - self->_firstDialogFrameTimestamp;
        if (window != nil && elapsed < 5.0 && [self viewIsScrolling:window])
            [self checkLaunchIdleAfter:0.25];
        else
            [self startAtLaunch];
    });
}

- (void)startAtLaunch
{
    if (self->_launchStartRequested || ![self shouldStartAtLaunch])
        return;
    self->_launchStartRequested = true;
    if (self->_runtimeReady)
    {
        [self dispatchAppEvent:@"START"];
        return;
    }
    self->_launchEventPending = true;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(45.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^
    {
        if (!self->_runtimeReady)
            OGPythonRuntimeLogThreadStacks(@"plugins not ready 45 s after start");
    });
    dispatch_async(dispatch_get_main_queue(), ^
    {
        [self ensureStarted:^(NSError *error)
        {
            if (error != nil)
            {
                self->_launchEventPending = false;
                OGPythonLog(6, @"pysdk", [@"Plugin runtime failed to start: " stringByAppendingString:error.localizedDescription ?: @""]);
            }
        }];
    });
}

- (void)pluginsEvent:(NSNotification *)notification
{
    NSDictionary *userInfo = notification.userInfo;
    NSString *name = userInfo[OGPluginsEventNameKey];
    if (![name isEqualToString:@"ready"])
        return;
    self->_runtimeReady = true;
    OGDiagnosticsTimingEnd("plugins_load");
    if (self->_launchEventPending)
    {
        self->_launchEventPending = false;
        [self dispatchAppEvent:@"START"];
    }
}

- (void)applicationDidEnterBackground:(NSNotification *)__unused notification
{
    [self dispatchAppEvent:@"PAUSE"];
}

- (void)applicationWillEnterForeground:(NSNotification *)__unused notification
{
    [self dispatchAppEvent:@"RESUME"];
}

- (void)applicationDidReceiveMemoryWarning:(NSNotification *)__unused notification
{
    [self dispatchAppEvent:@"LOW_MEMORY"];
}

- (void)applicationWillTerminate:(NSNotification *)__unused notification
{
    [self dispatchAppEvent:@"STOP"];
}

- (void)dispatchAppEvent:(NSString *)name
{
    if (![OGPythonRuntime sharedRuntime].running)
        return;
    [self callFunction:@"app_event" arguments:@[name] completion:nil];
}

- (bool)isRuntimeReady
{
    return self->_runtimeReady;
}

- (bool)shouldStartAtLaunch
{
    NSString *path = [[OGPythonRuntime sharedRuntime].dataPath stringByAppendingPathComponent:@"state.json"];
    NSData *data = [[NSData alloc] initWithContentsOfFile:path];
    if (data == nil)
        return false;
    id state = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![state isKindOfClass:[NSDictionary class]])
        return false;
    id engine = state[@"engine_enabled"];
    if ([engine respondsToSelector:@selector(boolValue)] && ![engine boolValue])
        return false;
    NSDictionary *plugins = [state[@"plugins"] isKindOfClass:[NSDictionary class]] ? state[@"plugins"] : nil;
    for (id key in plugins)
    {
        NSDictionary *entry = [plugins[key] isKindOfClass:[NSDictionary class]] ? plugins[key] : nil;
        if ([entry[@"enabled"] respondsToSelector:@selector(boolValue)] && [entry[@"enabled"] boolValue])
            return true;
    }
    return false;
}

- (void)ensureStarted:(void (^)(NSError *error))completion
{
    [[OGPythonRuntime sharedRuntime] startWithCompletion:completion];
}

- (void)callFunction:(NSString *)function arguments:(NSArray *)arguments completion:(void (^)(id result, NSError *error))completion
{
    void (^finish)(id, NSError *) = [completion copy];
    [self ensureStarted:^(NSError *startError)
    {
        if (startError != nil)
        {
            if (finish != nil)
                finish(nil, startError);
            return;
        }
        [[OGPythonRuntime sharedRuntime] performBlock:^
        {
            id result = nil;
            NSError *error = nil;
            PyObject *module = PyImport_ImportModule("onegram.api");
            PyObject *callable = module != NULL ? PyObject_GetAttrString(module, [function UTF8String]) : NULL;
            PyObject *pythonArguments = callable != NULL ? OGPythonFromFoundation(arguments ?: @[]) : NULL;
            PyObject *tuple = pythonArguments != NULL ? PySequence_Tuple(pythonArguments) : NULL;
            PyObject *value = tuple != NULL ? PyObject_CallObject(callable, tuple) : NULL;
            if (value == NULL)
                error = [NSError errorWithDomain:OGPythonRuntimeErrorDomain code:2 userInfo:@{NSLocalizedDescriptionKey: OGPythonTakeExceptionDescription() ?: @"Python call failed"}];
            else
                result = OGPythonToFoundation(value);
            Py_XDECREF(value);
            Py_XDECREF(tuple);
            Py_XDECREF(pythonArguments);
            Py_XDECREF(callable);
            Py_XDECREF(module);
            if (finish != nil)
            {
                dispatch_async(dispatch_get_main_queue(), ^
                {
                    finish(result, error);
                });
            }
        }];
    }];
}

@end

#endif
