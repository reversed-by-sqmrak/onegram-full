#import "OGMusicTrackHandoff.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>
#import <dispatch/dispatch.h>

#import "../OnegramPlatform/OGPlatformDispatch.h"
#import "../OnegramPlatform/OGPlatformUIKit.h"
#import "../thirdparty/SSignalKit/SSignalKit/SQueue.h"

@implementation OGMusicTrackHandoff
{
    SQueue *_queue;
    unsigned int _task;
}

- (instancetype)initWithQueue:(SQueue *)queue
{
    self = [super init];
    if (self != nil)
    {
        _queue = queue;
        _task = 0xFFFFFFFF;
    }
    return self;
}

- (void)noteRemainingPlaybackTime:(double)time
{
    if (time > 0.0 && time <= 8.0)
        [self holdIfInBackground];
}

- (void)holdIfInBackground
{
    if (_task != 0xFFFFFFFF)
        return;

    UIApplication *application = [UIApplication sharedApplication];
    if (application.applicationState == UIApplicationStateActive)
        return;

    __block unsigned int task = 0xFFFFFFFF;
    dispatch_block_t beginBlock = ^
    {
        task = OGPlatformBeginBackgroundTask(application, ^
        {
            OGPlatformEndBackgroundTask(application, task);
            [_queue dispatch:^
            {
                if (_task == task)
                    _task = 0xFFFFFFFF;
            }];
        });
    };
    if ([NSThread isMainThread])
        beginBlock();
    else
        dispatch_sync(dispatch_get_main_queue(), beginBlock);
    _task = task;
}

- (void)finish
{
    unsigned int task = _task;
    if (task == 0xFFFFFFFF)
        return;

    _task = 0xFFFFFFFF;
    OGPlatformDispatchOnMainThread(^
    {
        OGPlatformEndBackgroundTask([UIApplication sharedApplication], task);
    });
}

@end

#endif
