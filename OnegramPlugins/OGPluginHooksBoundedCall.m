#import "OGPluginHooksBoundedCall.h"

#if OG_PLUGINS_AVAILABLE

@implementation OGPluginHooksBoundedCall

- (instancetype)init
{
    self = [super init];
    if (self != nil)
        _semaphore = dispatch_semaphore_create(0);
    return self;
}

- (void)dealloc
{
#if !OS_OBJECT_USE_OBJC
    if (_semaphore != NULL)
        dispatch_release(_semaphore);
#endif
}

@end

#endif
