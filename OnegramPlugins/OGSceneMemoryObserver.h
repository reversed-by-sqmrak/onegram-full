#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@class OGSceneBudgetCache;

FOUNDATION_EXPORT OGSceneBudgetCache *OGSceneImageCache(void);
FOUNDATION_EXPORT OGSceneBudgetCache *OGSceneVideoCache(void);
FOUNDATION_EXPORT void OGSceneInstallMemoryObserver(void);

@interface OGSceneMemoryObserver : NSObject

- (void)memoryWarning:(NSNotification *)notification;
- (void)applicationBackground:(NSNotification *)notification;

@end

#endif
