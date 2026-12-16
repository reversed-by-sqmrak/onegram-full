#import "OGPluginChatListLoadTicker.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>

#import "OGPluginChatListLoadPanel.h"

@implementation OGPluginChatListLoadTicker

- (void)tick:(CADisplayLink *)link
{
    OGPluginChatListLoadPanel *panel = [self panel];
    [panel sampleFrame:link];
}

@end

#endif
