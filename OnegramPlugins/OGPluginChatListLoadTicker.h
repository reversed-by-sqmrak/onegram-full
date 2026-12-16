#import "OGPlugins.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@class CADisplayLink;
@class OGPluginChatListLoadPanel;

@interface OGPluginChatListLoadTicker : NSObject
{
    __weak OGPluginChatListLoadPanel *_panel;
}

@property (nonatomic, weak) OGPluginChatListLoadPanel *panel;

- (void)tick:(CADisplayLink *)link;

@end

#endif
