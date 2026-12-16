#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@class OGPluginSceneView;

@interface OGPluginSceneTicker : NSObject
{
    double _previous;
    NSHashTable *_scenes;
    NSTimer *_timer;
}

@property (nonatomic, strong) NSHashTable *scenes;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic) double previous;

+ (OGPluginSceneTicker *)shared;
- (void)addScene:(OGPluginSceneView *)scene;
- (void)removeScene:(OGPluginSceneView *)scene;
- (void)stopIfIdle;
- (void)tick:(NSTimer *)timer;

@end

#endif
