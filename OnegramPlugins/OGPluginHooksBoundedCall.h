#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@class OGPluginHookOutcome;

@interface OGPluginHooksBoundedCall : NSObject
{
@public
    dispatch_semaphore_t _semaphore;
    OGPluginHookOutcome *_outcome;
    bool _finished;
    bool _abandoned;
}

@end

#endif
