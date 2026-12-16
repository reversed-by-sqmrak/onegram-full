#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGProfileVideoView : UIView

@property (nonatomic, readonly) NSString *path;
@property (nonatomic, readonly) float volume;
@property (nonatomic) float dim;

- (id)initWithFrame:(CGRect)frame path:(NSString *)path volume:(float)volume;
- (void)preparePlayer;
- (void)assetLoaded:(id)asset;
- (id)compositionForTrack:(id)track asset:(id)asset;
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context;
- (void)showStill;
- (void)itemFinished:(NSNotification *)notification;
- (void)applicationActive:(NSNotification *)notification;
- (void)applicationBackground:(NSNotification *)notification;
- (void)memoryWarning:(NSNotification *)notification;
- (void)didMoveToWindow;
- (void)stop;
+ (Class)layerClass;

@end

#endif
