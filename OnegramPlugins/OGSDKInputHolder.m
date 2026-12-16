#import "OGSDKInputHolder.h"

#if OG_PLUGINS_AVAILABLE

#import <objc/runtime.h>

#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

@implementation OGSDKInputHolder

- (void)clicked:(id)sender
{
    id value = objc_getAssociatedObject(sender, _cmd);
    OGPluginUIInputButtonPressed([self controller], value);
}

@end

#endif
