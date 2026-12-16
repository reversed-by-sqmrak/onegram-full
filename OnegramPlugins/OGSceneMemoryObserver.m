#import "OGSceneMemoryObserver.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

#import "OGSceneBudgetCache.h"

static OGSceneBudgetCache *OGSceneImageCacheStorage = nil;
static OGSceneBudgetCache *OGSceneVideoCacheStorage = nil;

OGSceneBudgetCache *OGSceneImageCache(void)
{
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        OGSceneImageCacheStorage = [[OGSceneBudgetCache alloc] init];
    });
    OGSceneInstallMemoryObserver();
    return OGSceneImageCacheStorage;
}

OGSceneBudgetCache *OGSceneVideoCache(void)
{
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        OGSceneVideoCacheStorage = [[OGSceneBudgetCache alloc] init];
    });
    OGSceneInstallMemoryObserver();
    return OGSceneVideoCacheStorage;
}

void OGSceneInstallMemoryObserver(void)
{
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        OGSceneMemoryObserver *observer = [[OGSceneMemoryObserver alloc] init];
        NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
        [center addObserver:observer selector:@selector(memoryWarning:) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
        [center addObserver:observer selector:@selector(applicationBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    });
}

@implementation OGSceneMemoryObserver

- (void)memoryWarning:(NSNotification *)notification
{
    [OGSceneImageCache() removeAllObjects];
    [OGSceneVideoCache() removeAllObjects];
}

- (void)applicationBackground:(NSNotification *)notification
{
    [OGSceneImageCache() trimToFraction:0.5];
    [OGSceneVideoCache() trimToFraction:0.5];
}

@end

#endif
