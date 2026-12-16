#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGPluginUIWeakReference : NSObject
{
    __weak id _value;
}

@property (nonatomic, weak) id value;

@end

#endif
