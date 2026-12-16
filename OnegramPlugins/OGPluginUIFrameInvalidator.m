#import "OGPluginUIFrameInvalidator.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import "../submodules/LegacyComponents/LegacyComponents/TGHacks.h"
#import "OGPluginUI.h"

@implementation OGPluginUIFrameInvalidator

+ (OGPluginUIFrameInvalidator *)shared
{
    static OGPluginUIFrameInvalidator *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        instance = [[OGPluginUIFrameInvalidator alloc] init];
    });
    return instance;
}

- (void)invalidateController:(id)controller
{
    if (controller == nil)
        return;
    if (self->_controllers == nil)
        self->_controllers = TGWeakObjectHashTable();
    [self->_controllers addObject:controller];
    if (self->_link == nil)
    {
        self->_link = [CADisplayLink displayLinkWithTarget:self selector:@selector(flush:)];
        [self->_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    [self->_link setPaused:NO];
}

- (void)flush:(CADisplayLink *)link
{
    [link setPaused:YES];
    NSArray *controllers = [self->_controllers allObjects];
    [self->_controllers removeAllObjects];
    for (id<OGPluginUIConversationHost> controller in controllers)
        [controller pluginUIInvalidateItemLayout];
}

@end

#endif
