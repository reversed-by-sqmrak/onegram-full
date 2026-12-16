#import "OGProfileMediaController.h"

#if OG_PLUGINS_AVAILABLE

#import "OGProfileSupport.h"

@implementation OGProfileMediaController

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.view.backgroundColor = [UIColor blackColor];

    CGSize boundsSize = self.view.bounds.size;
    float width = boundsSize.width > 1.0f ? (float)boundsSize.width : 1.0f;
    float height = boundsSize.height > 1.0f ? (float)boundsSize.height : 1.0f;

    NSDictionary *description = @{
        @"size": @[@(width), @(height)],
        @"layers": @[
            @{
                @"kind": @"image",
                @"path": self.mediaPath ?: @"",
                @"format": self.mediaFormat ?: @"",
                @"fit": @"contain",
                @"frame": @[@0, @0, @(width), @(height)]
            }
        ]
    };

    OGPluginSceneView *scene = OGProfileSceneViewWithDescription(description);
    self.scene = scene;
    UIView *sceneView = (UIView *)scene;
    sceneView.frame = self.view.bounds;
    sceneView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:sceneView];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissViewer:)];
    [self.view addGestureRecognizer:tap];
}

- (void)dismissViewer:(UITapGestureRecognizer *)recognizer
{
    if (recognizer.state == UIGestureRecognizerStateEnded)
        [self dismissViewControllerAnimated:true completion:nil];
}

- (void)viewDidDisappear:(BOOL)animated
{
    [super viewDidDisappear:animated];
    [(id<OGPluginSceneViewAccess>)self.scene stop];
}

@end

#endif
