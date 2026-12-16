#import "OGPlugins.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginSceneView : UIView
{
    char _needsPlayback;
    CALayer *_sceneRoot;
    double _pausedAt;
    NSMutableArray *_dynamicEntries;
    unsigned int _generation;
    NSMutableArray *_emitters;
    char _sceneActive;
    NSMutableArray *_animatedEntries;
    NSMutableArray *_backdropEntries;
    char _captureFailed;
    NSMutableArray *_spectrumEntries;
    double _sceneTime;
    NSDictionary *_sceneDescription;
    unsigned int _pendingCaptureImages;
    NSMutableArray *_videoEntries;
}

@property (nonatomic, strong) CALayer *sceneRoot;
@property (nonatomic, strong) NSMutableArray *animatedEntries;
@property (nonatomic, strong) NSMutableArray *emitters;
@property (nonatomic, strong) NSMutableArray *dynamicEntries;
@property (nonatomic, strong) NSMutableArray *spectrumEntries;
@property (nonatomic, strong) NSMutableArray *backdropEntries;
@property (nonatomic, strong) NSMutableArray *videoEntries;
@property (nonatomic, strong) NSDictionary *sceneDescription;
@property (nonatomic) unsigned int generation;
@property (nonatomic) char sceneActive;
@property (nonatomic) char needsPlayback;
@property (nonatomic) double pausedAt;
@property (nonatomic) double sceneTime;
@property (nonatomic) unsigned int pendingCaptureImages;
@property (nonatomic) char captureFailed;

+ (id)textWidthForDescription:(id)description;
+ (OGPluginSceneView *)viewWithDescription:(id)description;
- (instancetype)initWithDescription:(id)description;
- (char)updateDescription:(id)description;
- (void)updateNodes:(id)oldNodes withNodes:(id)newNodes layers:(id)layers;
- (void)applyAnimations:(id)animations layer:(CALayer *)layer origin:(CGPoint)origin;
- (void)prepareBitmap:(id)node layer:(CALayer *)layer frame:(CGRect)frame;
- (void)prepareMesh:(id)node layer:(CALayer *)layer frame:(CGRect)frame;
- (void)prepareAnimation:(id)node;
- (void)requestFrame:(id)node index:(unsigned int)index poster:(char)poster;
- (void)buildNodes:(id)nodes parent:(CALayer *)parent origin:(CGPoint)origin;
- (void)layoutSubviews;
- (void)didMoveToSuperview;
- (void)refreshBackdrops;
- (char)isVisibleInWindow;
- (void)updatePlayback:(char)playback;
- (void)refreshVisibility;
- (void)advanceFrames:(double)delta;
- (void)advanceSpectrum;
- (void)advanceDynamics;
- (void)prepareCaptureAtTime:(double)time;
- (void)applyCaptureTimeline:(id)nodes layers:(id)layers time:(double)time;
- (char)captureReady;
- (void)didMoveToWindow;
- (void)stop;

@end

#endif
