#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@class OGPluginSceneView;

@interface OGProfileMediaController : UIViewController

@property (nonatomic, copy) NSString *mediaPath;
@property (nonatomic, copy) NSString *mediaFormat;
@property (nonatomic, strong) OGPluginSceneView *scene;

- (void)viewDidLoad;
- (void)dismissViewer:(UITapGestureRecognizer *)recognizer;
- (void)viewDidDisappear:(BOOL)animated;

@end

#endif
