#import "OGProfileVideoView.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <AVFoundation/AVFoundation.h>

#import "../OnegramRuntime/OGCPUProfiler.h"
#import "../OnegramRuntime/OGDeviceTier.h"
#import "../OnegramRuntime/OGDiagnostics.h"

static int32_t OGProfileVideoEstimatedKilobytesTotal = 0;
static int32_t OGProfileVideoPlayerCount = 0;
static dispatch_once_t OGProfileVideoMetricsOnceToken;
static char OGProfileVideoStatusContext;

@implementation OGProfileVideoView
{
    AVPlayer *_player;
    AVPlayerItem *_item;
    AVURLAsset *_asset;
    UIImageView *_still;
    int _estimatedKilobytes;
}

+ (Class)layerClass
{
    return [AVPlayerLayer class];
}

- (id)initWithFrame:(CGRect)frame path:(NSString *)path volume:(float)volume
{
    if (![path isKindOfClass:[NSString class]])
        return nil;
    if (![[NSFileManager defaultManager] isReadableFileAtPath:path])
        return nil;

    NSString *resolvedPath = [path stringByResolvingSymlinksInPath];
    NSString *home = [NSHomeDirectory() stringByResolvingSymlinksInPath];
    if (![resolvedPath hasPrefix:[home stringByAppendingString:@"/"]])
        return nil;

    self = [super initWithFrame:frame];
    if (self != nil)
    {
        _path = [path copy];
        _volume = MIN(0.65f, volume);
        if (_volume < 0.0f)
            _volume = 0.0f;

        self.userInteractionEnabled = false;
        self.backgroundColor = [UIColor blackColor];
        [self preparePlayer];
    }
    return self;
}

- (void)preparePlayer
{
    if (_item != nil)
        return;

    NSURL *url = [NSURL fileURLWithPath:_path];
    _asset = [AVURLAsset URLAssetWithURL:url options:nil];
    _item = [AVPlayerItem playerItemWithAsset:_asset];
    [_item addObserver:self forKeyPath:@"status" options:0 context:&OGProfileVideoStatusContext];
    _player = [AVPlayer playerWithPlayerItem:_item];

    dispatch_once(&OGProfileVideoMetricsOnceToken, ^
    {
        OGCPUProfilerRegisterMemoryCounter(@"profile_video", ^uint64_t
        {
            return (uint64_t)__sync_fetch_and_add(&OGProfileVideoEstimatedKilobytesTotal, 0) * 1024;
        });
        OGCPUProfilerRegisterMemoryCounter(@"count.profile_video_players", ^uint64_t
        {
            return (uint64_t)__sync_fetch_and_add(&OGProfileVideoPlayerCount, 0);
        });
    });

    CGFloat scale = [[UIScreen mainScreen] scale];
    float width = MAX(1.0f, (float)(self.bounds.size.width * scale));
    float height = MAX(1.0f, (float)(self.bounds.size.height * scale));
    float kilobytes = ceilf(width * height * 12.0f * (1.0f / 1024.0f));
    int estimated = kilobytes > (float)INT_MAX ? INT_MAX : (int)kilobytes;
    _estimatedKilobytes = estimated;
    __sync_fetch_and_add(&OGProfileVideoEstimatedKilobytesTotal, estimated);
    __sync_fetch_and_add(&OGProfileVideoPlayerCount, 1);

    _player.actionAtItemEnd = AVPlayerActionAtItemEndNone;
    AVPlayerLayer *playerLayer = (AVPlayerLayer *)self.layer;
    playerLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    playerLayer.player = _player;

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(itemFinished:) name:AVPlayerItemDidPlayToEndTimeNotification object:_item];
    [center addObserver:self selector:@selector(applicationActive:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [center addObserver:self selector:@selector(applicationBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [center addObserver:self selector:@selector(memoryWarning:) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];

    AVURLAsset *asset = _asset;
    __weak OGProfileVideoView *weakSelf = self;
    [asset loadValuesAsynchronouslyForKeys:@[@"tracks", @"playable", @"duration"] completionHandler:^
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            OGProfileVideoView *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf assetLoaded:asset];
        });
    }];
}

- (void)assetLoaded:(id)assetValue
{
    AVURLAsset *asset = (AVURLAsset *)assetValue;
    if (_asset != asset || _item == nil)
        return;

    NSError *error = nil;
    AVKeyValueStatus status = [asset statusOfValueForKey:@"tracks" error:&error];
    if (status != AVKeyValueStatusLoaded)
    {
        if (OGDiagnosticsActive)
            NSLog(@"PROFILEVIDEO tracks failed file=%@ error=%@", [[asset URL] lastPathComponent], error);
        [self showStill];
        return;
    }

    AVAssetTrack *videoTrack = [[asset tracksWithMediaType:AVMediaTypeVideo] firstObject];
    if (OGDiagnosticsActive)
    {
        CGSize naturalSize = videoTrack != nil ? videoTrack.naturalSize : CGSizeZero;
        float frameRate = videoTrack != nil ? [videoTrack nominalFrameRate] : 0.0f;
        NSUInteger audioCount = [[asset tracksWithMediaType:AVMediaTypeAudio] count];
        NSLog(@"PROFILEVIDEO loaded file=%@ playable=%d size=%.0fx%.0f fps=%.1f audio=%lu volume=%.3f",
              [[asset URL] lastPathComponent], [asset isPlayable], naturalSize.width, naturalSize.height, frameRate, (unsigned long)audioCount, _volume);
    }

    if ([asset isPlayable])
    {
        if (videoTrack != nil)
        {
            CGSize naturalSize = videoTrack.naturalSize;
            CGAffineTransform preferredTransform = videoTrack.preferredTransform;
            CGRect transformedRect = CGRectApplyAffineTransform(CGRectMake(0.0f, 0.0f, naturalSize.width, naturalSize.height), preferredTransform);
            CGFloat screenDimension = MAX(self.bounds.size.width, self.bounds.size.height) * [[UIScreen mainScreen] scale];
            CGFloat videoDimension = MAX(fabs(transformedRect.size.width), fabs(transformedRect.size.height));
            BOOL needsComposition = [videoTrack nominalFrameRate] > 30.0f || (OGDeviceTierCurrent() == OGDeviceTierLow && videoDimension > screenDimension);
            if (needsComposition)
            {
                AVVideoComposition *composition = [self compositionForTrack:videoTrack asset:asset];
                _item.videoComposition = composition;
                if (OGDiagnosticsActive && composition != nil)
                {
                    NSLog(@"PROFILEVIDEO composition source=%.0fx%.0f output=%.0fx%.0f fps=%.1f target=30",
                          fabs(transformedRect.size.width), fabs(transformedRect.size.height),
                          composition.renderSize.width, composition.renderSize.height, [videoTrack nominalFrameRate]);
                }
            }
        }

        NSMutableArray *inputParameters = [[NSMutableArray alloc] init];
        for (AVAssetTrack *audioTrack in [asset tracksWithMediaType:AVMediaTypeAudio])
        {
            AVMutableAudioMixInputParameters *parameters = [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:audioTrack];
            [parameters setVolume:_volume atTime:kCMTimeZero];
            [inputParameters addObject:parameters];
        }
        AVMutableAudioMix *audioMix = [AVMutableAudioMix audioMix];
        audioMix.inputParameters = inputParameters;
        _item.audioMix = audioMix;
    }
    else
    {
        [self showStill];
    }
}

- (id)compositionForTrack:(id)trackValue asset:(id)assetValue
{
    AVAssetTrack *track = (AVAssetTrack *)trackValue;
    AVURLAsset *asset = (AVURLAsset *)assetValue;
    if (track == nil)
        return nil;

    CGSize naturalSize = track.naturalSize;
    CGAffineTransform preferredTransform = track.preferredTransform;
    CGRect transformedRect = CGRectApplyAffineTransform(CGRectMake(0.0f, 0.0f, naturalSize.width, naturalSize.height), preferredTransform);
    CGFloat sourceLongSide = MAX(transformedRect.size.width, transformedRect.size.height);
    if (sourceLongSide <= 0.0f)
        return nil;

    CGFloat boundsLongSide = MAX(self.bounds.size.width, self.bounds.size.height);
    CGFloat scale = MIN(1.0f, (boundsLongSide * [[UIScreen mainScreen] scale]) / sourceLongSide);

    AVMutableVideoComposition *composition = [AVMutableVideoComposition videoComposition];
    composition.frameDuration = CMTimeMake(1, 30);

    float renderWidth = roundf((float)(scale * fabs(transformedRect.size.width) * 0.5f)) * 2.0f;
    float renderHeight = roundf((float)(scale * fabs(transformedRect.size.height) * 0.5f)) * 2.0f;
    if (renderWidth <= 2.0f)
        renderWidth = 2.0f;
    if (renderHeight <= 2.0f)
        renderHeight = 2.0f;
    composition.renderSize = CGSizeMake(renderWidth, renderHeight);

    AVMutableVideoCompositionInstruction *instruction = [AVMutableVideoCompositionInstruction videoCompositionInstruction];
    instruction.timeRange = CMTimeRangeMake(kCMTimeZero, asset.duration);

    AVMutableVideoCompositionLayerInstruction *layerInstruction = [AVMutableVideoCompositionLayerInstruction videoCompositionLayerInstructionWithAssetTrack:track];
    CGAffineTransform transform = CGAffineTransformConcat(preferredTransform, CGAffineTransformMakeTranslation(-transformedRect.origin.x, -transformedRect.origin.y));
    transform = CGAffineTransformConcat(transform, CGAffineTransformMakeScale(scale, scale));
    [layerInstruction setTransform:transform atTime:kCMTimeZero];
    instruction.layerInstructions = @[layerInstruction];
    composition.instructions = @[instruction];

    return composition;
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context
{
    if (context == &OGProfileVideoStatusContext)
    {
        AVPlayerItem *item = (AVPlayerItem *)object;
        __weak OGProfileVideoView *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^
        {
            OGProfileVideoView *strongSelf = weakSelf;
            if (strongSelf == nil || item != strongSelf->_item)
                return;
            if (item.status == AVPlayerItemStatusFailed)
            {
                if (OGDiagnosticsActive)
                    NSLog(@"PROFILEVIDEO failed file=%@ error=%@", [[strongSelf->_asset URL] lastPathComponent], item.error);
                [strongSelf showStill];
            }
            else if (item.status == AVPlayerItemStatusReadyToPlay && OGDiagnosticsActive)
            {
                CGSize presentationSize = item.presentationSize;
                NSLog(@"PROFILEVIDEO ready file=%@ presentation=%.0fx%.0f", [[strongSelf->_asset URL] lastPathComponent], presentationSize.width, presentationSize.height);
            }
        });
        return;
    }
    [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}

- (void)showStill
{
    if (_still != nil || _asset == nil)
        return;

    _still = [[UIImageView alloc] initWithFrame:self.bounds];
    _still.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _still.contentMode = UIViewContentModeScaleAspectFill;
    _still.clipsToBounds = true;
    [self insertSubview:_still atIndex:0];

    AVAssetImageGenerator *generator = [AVAssetImageGenerator assetImageGeneratorWithAsset:_asset];
    generator.appliesPreferredTrackTransform = true;
    CGFloat scale = [[UIScreen mainScreen] scale];
    generator.maximumSize = CGSizeMake(MAX(1.0f, self.bounds.size.width * scale), MAX(1.0f, self.bounds.size.height * scale));

    NSString *fileName = [[_asset URL] lastPathComponent];
    __weak OGProfileVideoView *weakSelf = self;
    [generator generateCGImagesAsynchronouslyForTimes:@[[NSValue valueWithCMTime:kCMTimeZero]] completionHandler:^(CMTime requestedTime, CGImageRef image, CMTime actualTime, AVAssetImageGeneratorResult result, NSError *error)
    {
        UIImage *stillImage = image != NULL ? [UIImage imageWithCGImage:image] : nil;
        if (stillImage == nil && OGDiagnosticsActive)
            NSLog(@"PROFILEVIDEO still failed file=%@ error=%@", fileName, error);
        dispatch_async(dispatch_get_main_queue(), ^
        {
            OGProfileVideoView *strongSelf = weakSelf;
            if (strongSelf != nil && strongSelf->_still != nil)
                strongSelf->_still.image = stillImage;
        });
    }];
}

- (void)itemFinished:(NSNotification *)notification
{
    [_player seekToTime:kCMTimeZero];
    if (self.window != nil)
        [_player play];
}

- (void)applicationActive:(NSNotification *)notification
{
    if (self.window != nil)
        [_player play];
}

- (void)applicationBackground:(NSNotification *)notification
{
    [_player pause];
}

- (void)memoryWarning:(NSNotification *)notification
{
    if (self.window == nil)
        [self stop];
}

- (void)didMoveToWindow
{
    [super didMoveToWindow];
    if (self.window != nil)
    {
        if (_item == nil)
            [self preparePlayer];
        [_player play];
    }
    else
    {
        [_player pause];
    }
}

- (void)stop
{
    if (_item == nil)
        return;

    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_item removeObserver:self forKeyPath:@"status" context:&OGProfileVideoStatusContext];
    [_player pause];
    ((AVPlayerLayer *)self.layer).player = nil;
    [_player replaceCurrentItemWithPlayerItem:nil];
    _player = nil;
    _item = nil;
    _asset = nil;

    [_still removeFromSuperview];
    _still = nil;

    if (_estimatedKilobytes != 0)
    {
        __sync_fetch_and_sub(&OGProfileVideoEstimatedKilobytesTotal, _estimatedKilobytes);
        __sync_fetch_and_sub(&OGProfileVideoPlayerCount, 1);
        _estimatedKilobytes = 0;
    }
}

- (void)dealloc
{
    [self stop];
}

@end

#endif
