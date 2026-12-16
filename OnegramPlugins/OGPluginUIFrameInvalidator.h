#import "OGPlugins.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginUIFrameInvalidator : NSObject
{
    CADisplayLink *_link;
    NSHashTable *_controllers;
}

@property (nonatomic, strong) NSHashTable *controllers;
@property (nonatomic, strong) CADisplayLink *link;

+ (OGPluginUIFrameInvalidator *)shared;
- (void)invalidateController:(id)controller;
- (void)flush:(CADisplayLink *)link;

@end

#endif
