#import "OGPluginSceneTicker.h"

#if OG_PLUGINS_AVAILABLE

#import "../submodules/LegacyComponents/LegacyComponents/TGHacks.h"
#import "../Telegraph/TGAnimatedStickerFrames.h"
#import "OGPluginSceneView.h"

@implementation OGPluginSceneTicker

+ (OGPluginSceneTicker *)shared
{
    static OGPluginSceneTicker *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        instance = [[OGPluginSceneTicker alloc] init];
    });
    return instance;
}

- (id)init
{
    self = [super init];
    if (self != nil)
        self->_scenes = TGWeakObjectHashTable();
    return self;
}

- (void)addScene:(OGPluginSceneView *)scene
{
    [self->_scenes addObject:scene];
    if (self->_timer == nil)
    {
        TGAnimatedStickerTier tier = TGAnimatedStickerCurrentTier();
        double framesPerSecond = tier.framesPerSecond > 1 ? (double)tier.framesPerSecond : 1.0;
        self->_previous = CACurrentMediaTime();
        self->_timer = [NSTimer timerWithTimeInterval:1.0 / framesPerSecond target:self selector:@selector(tick:) userInfo:nil repeats:YES];
        NSString *mode = tier.animatesWhileScrolling ? NSRunLoopCommonModes : NSDefaultRunLoopMode;
        [[NSRunLoop mainRunLoop] addTimer:self->_timer forMode:mode];
    }
}

- (void)removeScene:(OGPluginSceneView *)scene
{
    [self->_scenes removeObject:scene];
    [self stopIfIdle];
}

- (void)stopIfIdle
{
    if (self->_timer == nil)
        return;
    if ([[self->_scenes allObjects] count] == 0)
    {
        [self->_timer invalidate];
        self->_timer = nil;
    }
}

- (void)tick:(NSTimer *)timer
{
    double now = CACurrentMediaTime();
    double previous = self->_previous;
    self->_previous = now;
    TGAnimatedStickerTier tier = TGAnimatedStickerCurrentTier();
    NSInteger remaining = tier.maximumPlayingCount;
    NSArray *scenes = [self->_scenes allObjects];
    if ([scenes count] == 0)
    {
        [self stopIfIdle];
        return;
    }
    double delta = now - previous;
    if (delta < 0.0)
        delta = 0.0;
    if (delta > 0.15)
        delta = 0.15;
    for (OGPluginSceneView *scene in scenes)
    {
        if (remaining == 0)
        {
            [scene updatePlayback:NO];
            continue;
        }
        bool visible = [scene isVisibleInWindow];
        [scene updatePlayback:visible];
        if (visible)
        {
            [scene advanceFrames:delta];
            remaining -= 1;
        }
    }
}

@end

#endif
