#import "TGQRCodeScanController.h"

#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGModernButton.h"

#import "../OnegramPlugins/OGPlatformQRCodeDetection.h"
#import "../OnegramPlugins/OGPlatformQRCodeDetector.h"
#import "TGApplication.h"
#import "TGQRCodeScanController.h"

@interface TGQRCodeScanController () <AVCaptureVideoDataOutputSampleBufferDelegate>
@end

static CGFloat TGQRCodeScanCornerRadius(CGFloat minEdge)
{
    return MIN(18.0f, minEdge * 0.25f);
}

static CGPoint TGQRCodeScanNormalizedDirection(CGPoint from, CGPoint to)
{
    CGFloat dx = to.x - from.x;
    CGFloat dy = to.y - from.y;
    CGFloat length = sqrtf(dx * dx + dy * dy);
    if (length < 0.0001f)
        return CGPointZero;
    return CGPointMake(dx / length, dy / length);
}

static CGPathRef TGQRCodeScanCornerPath(const CGPoint *corners, bool framePath)
{
    CGFloat minEdge = CGFLOAT_MAX;
    for (int index = 0; index < 4; index++)
    {
        CGPoint first = corners[index];
        CGPoint second = corners[(index + 1) % 4];
        CGFloat dx = second.x - first.x;
        CGFloat dy = second.y - first.y;
        CGFloat length = sqrtf(dx * dx + dy * dy);
        if (length < minEdge)
            minEdge = length;
    }
    CGFloat radius = TGQRCodeScanCornerRadius(minEdge);
    CGMutablePathRef path = CGPathCreateMutable();
    if (framePath)
    {
        CGFloat arm = MIN(34.0f, minEdge / 2.5f);
        for (int index = 0; index < 4; index++)
        {
            CGPoint current = corners[index];
            CGPoint previous = corners[(index + 3) % 4];
            CGPoint next = corners[(index + 1) % 4];
            CGPoint previousDirection = TGQRCodeScanNormalizedDirection(current, previous);
            CGPoint nextDirection = TGQRCodeScanNormalizedDirection(current, next);
            CGPoint start = CGPointMake(current.x + previousDirection.x * arm, current.y + previousDirection.y * arm);
            CGPoint end = CGPointMake(current.x + nextDirection.x * arm, current.y + nextDirection.y * arm);
            CGPathMoveToPoint(path, NULL, start.x, start.y);
            CGPathAddArcToPoint(path, NULL, current.x, current.y, end.x, end.y, radius);
            CGPathAddLineToPoint(path, NULL, end.x, end.y);
        }
    }
    else
    {
        for (int index = 0; index < 4; index++)
        {
            CGPoint current = corners[index];
            CGPoint previous = corners[(index + 3) % 4];
            CGPoint next = corners[(index + 1) % 4];
            CGPoint midpoint = CGPointMake((current.x + previous.x) * 0.5f, (current.y + previous.y) * 0.5f);
            if (index == 0)
                CGPathMoveToPoint(path, NULL, midpoint.x, midpoint.y);
            else
                CGPathAddLineToPoint(path, NULL, midpoint.x, midpoint.y);
            CGPathAddArcToPoint(path, NULL, current.x, current.y, next.x, next.y, radius);
        }
        CGPathCloseSubpath(path);
    }
    return path;
}

@implementation TGQRCodeScanController
{
    NSString *_titleText;
    NSString *_hintText;
    NSString *_invalidHintText;
    UIView *_previewView;
    CAShapeLayer *_dimLayer;
    CAShapeLayer *_frameLayer;
    UILabel *_titleLabel;
    UILabel *_hintLabel;
    UILabel *_invalidLabel;
    TGModernButton *_cancelButton;
    TGModernButton *_torchButton;
    CGPoint _currentCorners[4];
    bool _tracking;
    bool _finished;
    bool _statusBarWasHidden;
    NSTimer *_lostTimer;
    NSTimer *_invalidTimer;
    AVCaptureSession *_session;
    AVCaptureDevice *_device;
    AVCaptureVideoPreviewLayer *_previewLayer;
    AVCaptureVideoDataOutput *_videoOutput;
    dispatch_queue_t _videoQueue;
    OGPlatformQRCodeDetector *_detector;
    NSString *(^_payloadAssembler)(NSString *, NSString **);
    void (^_completion)(NSString *);
    bool (^_payloadFilter)(NSString *);
}

+ (bool)isAvailable
{
    if (NSClassFromString(@"AVCaptureVideoDataOutput") == nil)
        return false;
    return [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo] != nil;
}

- (instancetype)initWithTitle:(NSString *)title hint:(NSString *)hint invalidHint:(NSString *)invalidHint
{
    self = [super init];
    if (self != nil)
    {
        _titleText = title;
        _hintText = hint;
        _invalidHintText = invalidHint;
        [self setWantsFullScreenLayout:true];
        _videoQueue = dispatch_queue_create("org.onegram.qrscan", NULL);
        _detector = [[OGPlatformQRCodeDetector alloc] init];
    }
    return self;
}

- (void)dealloc
{
    [_lostTimer invalidate];
    [_invalidTimer invalidate];
    [_session stopRunning];
    if (_videoQueue != NULL)
        dispatch_release(_videoQueue);
}

- (UILabel *)overlayLabelWithFont:(UIFont *)font
{
    UILabel *label = [[UILabel alloc] init];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = [UIColor whiteColor];
    label.font = font;
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;
    label.shadowColor = [UIColor colorWithWhite:0.0f alpha:0.8f];
    label.shadowOffset = CGSizeMake(0.0f, 1.0f);
    return label;
}

- (id)overlayButtonWithTitle:(NSString *)title action:(SEL)action
{
    TGModernButton *button = [[TGModernButton alloc] init];
    button.modernHighlight = true;
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    button.titleLabel.font = TGMediumSystemFontOfSize(17.0f);
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)loadView
{
    [super loadView];

    self.view.backgroundColor = [UIColor blackColor];

    _previewView = [[UIView alloc] initWithFrame:self.view.bounds];
    _previewView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _previewView.backgroundColor = [UIColor blackColor];
    [self.view addSubview:_previewView];

    _dimLayer = [CAShapeLayer layer];
    _dimLayer.fillColor = [UIColor colorWithWhite:0.0f alpha:0.75f].CGColor;
    _dimLayer.fillRule = kCAFillRuleEvenOdd;
    [self.view.layer addSublayer:_dimLayer];

    _frameLayer = [CAShapeLayer layer];
    _frameLayer.fillColor = [UIColor clearColor].CGColor;
    _frameLayer.strokeColor = [UIColor whiteColor].CGColor;
    _frameLayer.lineWidth = 4.0f;
    _frameLayer.lineCap = kCALineCapRound;
    _frameLayer.lineJoin = kCALineJoinRound;
    [self.view.layer addSublayer:_frameLayer];

    _titleLabel = [self overlayLabelWithFont:TGBoldSystemFontOfSize(22.0f)];
    _titleLabel.text = _titleText;
    [self.view addSubview:_titleLabel];

    _hintLabel = [self overlayLabelWithFont:TGSystemFontOfSize(15.0f)];
    _hintLabel.text = _hintText;
    [self.view addSubview:_hintLabel];

    _invalidLabel = [self overlayLabelWithFont:TGMediumSystemFontOfSize(15.0f)];
    _invalidLabel.text = _invalidHintText;
    _invalidLabel.alpha = 0.0f;
    [self.view addSubview:_invalidLabel];

    _cancelButton = [self overlayButtonWithTitle:TGLocalized(@"Common.Cancel") action:@selector(cancelPressed)];
    [self.view addSubview:_cancelButton];

    _torchButton = [self overlayButtonWithTitle:TGLocalized(@"QRScan.TorchOn") action:@selector(torchPressed)];
    _torchButton.hidden = true;
    [self.view addSubview:_torchButton];

    [self setupCapture];
    [self layoutOverlay];
}

- (void)setupCapture
{
    _device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
    if (_device == nil)
        return;

    NSError *error = nil;
    AVCaptureDeviceInput *input = [AVCaptureDeviceInput deviceInputWithDevice:_device error:&error];
    if (input == nil)
        return;

    _session = [[AVCaptureSession alloc] init];
    if ([_session canSetSessionPreset:AVCaptureSessionPreset640x480])
        _session.sessionPreset = AVCaptureSessionPreset640x480;
    if (![_session canAddInput:input])
    {
        _session = nil;
        return;
    }
    [_session addInput:input];

    AVCaptureVideoDataOutput *videoOutput = [[AVCaptureVideoDataOutput alloc] init];
    videoOutput.alwaysDiscardsLateVideoFrames = true;
    NSNumber *preferredFormat = @(875704438);
    NSNumber *pixelFormat = [videoOutput.availableVideoCVPixelFormatTypes containsObject:preferredFormat] ? preferredFormat : @(1111970369);
    videoOutput.videoSettings = @{ (id)kCVPixelBufferPixelFormatTypeKey: pixelFormat };
    [videoOutput setSampleBufferDelegate:self queue:_videoQueue];
    if (![_session canAddOutput:videoOutput])
    {
        _session = nil;
        return;
    }
    [_session addOutput:videoOutput];
    _videoOutput = videoOutput;

    if ([_device lockForConfiguration:NULL])
    {
        if ([_device isFocusModeSupported:AVCaptureFocusModeContinuousAutoFocus])
            _device.focusMode = AVCaptureFocusModeContinuousAutoFocus;
        [_device unlockForConfiguration];
    }

    _previewLayer = [[AVCaptureVideoPreviewLayer alloc] initWithSession:_session];
    _previewLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    _previewLayer.frame = _previewView.bounds;
    [_previewView.layer addSublayer:_previewLayer];
    _torchButton.hidden = !_device.hasTorch;
}

- (CGFloat)textBottom
{
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = 0.0f;
    if (_hintLabel.text != nil)
    {
        CGSize size = [_hintLabel.text sizeWithFont:_hintLabel.font constrainedToSize:CGSizeMake(width - 48.0f, 100.0f) lineBreakMode:NSLineBreakByWordWrapping];
        height = size.height;
    }
    return ceilf(height) + 88.0f;
}

- (CGRect)scanFrame
{
    CGRect bounds = self.view.bounds;
    CGFloat textBottom = [self textBottom];
    CGFloat availableHeight = bounds.size.height - 108.0f - textBottom;
    CGFloat side = floorf(MIN(MIN(bounds.size.width, bounds.size.height) * 0.72f, availableHeight));
    side = MAX(120.0f, side);
    CGFloat originY = textBottom + 20.0f + MAX(0.0f, floorf((availableHeight - side) * 0.5f));
    CGFloat originX = floorf((bounds.size.width - side) * 0.5f);
    return CGRectMake(originX, originY, side, side);
}

- (void)defaultCorners:(CGPoint *)corners
{
    CGRect frame = [self scanFrame];
    corners[0] = CGPointMake(CGRectGetMinX(frame), CGRectGetMinY(frame));
    corners[1] = CGPointMake(CGRectGetMaxX(frame), CGRectGetMinY(frame));
    corners[2] = CGPointMake(CGRectGetMaxX(frame), CGRectGetMaxY(frame));
    corners[3] = CGPointMake(CGRectGetMinX(frame), CGRectGetMaxY(frame));
}

- (void)applyCorners:(const CGPoint *)corners animated:(bool)animated
{
    memcpy(_currentCorners, corners, sizeof(_currentCorners));

    CGPathRef cornerPath = TGQRCodeScanCornerPath(corners, false);
    CGPathRef framePath = TGQRCodeScanCornerPath(corners, true);
    CGMutablePathRef dimPath = CGPathCreateMutable();
    CGPathAddRect(dimPath, NULL, self.view.bounds);
    CGPathAddPath(dimPath, NULL, cornerPath);

    if (animated)
    {
        CABasicAnimation *dimAnimation = [CABasicAnimation animationWithKeyPath:@"path"];
        CGPathRef dimFromPath = (CGPathRef)(__bridge CGPathRef)[_dimLayer.presentationLayer path];
        if (dimFromPath == NULL)
            dimFromPath = _dimLayer.path;
        dimAnimation.fromValue = (__bridge id)dimFromPath;
        dimAnimation.toValue = (__bridge id)dimPath;
        dimAnimation.duration = 0.2f;
        CAMediaTimingFunction *timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        dimAnimation.timingFunction = timingFunction;
        [_dimLayer addAnimation:dimAnimation forKey:@"path"];

        CABasicAnimation *frameAnimation = [CABasicAnimation animationWithKeyPath:@"path"];
        CGPathRef frameFromPath = (CGPathRef)(__bridge CGPathRef)[_frameLayer.presentationLayer path];
        if (frameFromPath == NULL)
            frameFromPath = _frameLayer.path;
        frameAnimation.fromValue = (__bridge id)frameFromPath;
        frameAnimation.toValue = (__bridge id)framePath;
        frameAnimation.duration = 0.2f;
        frameAnimation.timingFunction = timingFunction;
        [_frameLayer addAnimation:frameAnimation forKey:@"path"];
    }

    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _dimLayer.path = dimPath;
    _frameLayer.path = framePath;
    [CATransaction commit];

    CGPathRelease(cornerPath);
    CGPathRelease(dimPath);
    CGPathRelease(framePath);
}

- (void)layoutOverlay
{
    CGRect bounds = self.view.bounds;
    _previewLayer.frame = _previewView.bounds;
    _dimLayer.frame = bounds;
    _frameLayer.frame = bounds;

    if (!_tracking)
    {
        CGPoint corners[4];
        [self defaultCorners:corners];
        [self applyCorners:corners animated:false];
    }

    CGRect scanFrame = [self scanFrame];
    _titleLabel.frame = CGRectMake(24.0f, 54.0f, bounds.size.width - 48.0f, 28.0f);
    _hintLabel.frame = CGRectMake(24.0f, CGRectGetMaxY(_titleLabel.frame) + 6.0f, bounds.size.width - 48.0f, MAX(0.0f, [self textBottom] - (CGRectGetMaxY(_titleLabel.frame) + 6.0f)));
    _invalidLabel.frame = CGRectMake(24.0f, CGRectGetMaxY(scanFrame) + 12.0f, bounds.size.width - 48.0f, 40.0f);
    _cancelButton.frame = CGRectMake(8.0f, 8.0f, 90.0f, 36.0f);
    _torchButton.frame = CGRectMake(floorf((bounds.size.width - 200.0f) * 0.5f), bounds.size.height - 72.0f, 200.0f, 44.0f);
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];
    [self layoutOverlay];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];

    _statusBarWasHidden = [UIApplication sharedApplication].isStatusBarHidden;
    if (iosMajorVersion() > 6)
    {
        SEL selector = NSSelectorFromString(@"setNeedsStatusBarAppearanceUpdate");
        if ([self respondsToSelector:selector])
        {
            void (*function)(id, SEL) = (void (*)(id, SEL))[self methodForSelector:selector];
            function(self, selector);
        }
    }
    else
    {
        [(TGApplication *)[UIApplication sharedApplication] forceSetStatusBarHidden:true withAnimation:UIStatusBarAnimationNone];
    }

    [self layoutOverlay];
    [_videoOutput setSampleBufferDelegate:self queue:_videoQueue];
    dispatch_async(_videoQueue, ^
    {
        [self->_session startRunning];
    });
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];

    if (iosMajorVersion() <= 6)
        [(TGApplication *)[UIApplication sharedApplication] forceSetStatusBarHidden:_statusBarWasHidden withAnimation:UIStatusBarAnimationNone];
    [self setTorchEnabled:false];
    AVCaptureSession *session = _session;
    dispatch_async(_videoQueue, ^
    {
        [session stopRunning];
    });
}

- (void)viewDidDisappear:(BOOL)animated
{
    [super viewDidDisappear:animated];
    [_videoOutput setSampleBufferDelegate:nil queue:NULL];
}

- (BOOL)prefersStatusBarHidden
{
    return YES;
}

- (BOOL)shouldAutorotate
{
    return NO;
}

- (NSUInteger)supportedInterfaceOrientations
{
    return UIInterfaceOrientationMaskPortrait;
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)interfaceOrientation
{
    return interfaceOrientation == UIInterfaceOrientationPortrait;
}

- (void)setTorchEnabled:(bool)enabled
{
    if (_device.hasTorch && _device.torchMode != (enabled ? AVCaptureTorchModeOn : AVCaptureTorchModeOff) && [_device isTorchModeSupported:(enabled ? AVCaptureTorchModeOn : AVCaptureTorchModeOff)])
    {
        if ([_device lockForConfiguration:NULL])
        {
            _device.torchMode = enabled ? AVCaptureTorchModeOn : AVCaptureTorchModeOff;
            [_device unlockForConfiguration];
        }
        [_torchButton setTitle:TGLocalized(enabled ? @"QRScan.TorchOff" : @"QRScan.TorchOn") forState:UIControlStateNormal];
    }
}

- (void)torchPressed
{
    [self setTorchEnabled:_device.torchMode != AVCaptureTorchModeOn];
}

- (void)cancelPressed
{
    if (!_finished)
    {
        _finished = true;
        if (_completion != nil)
            _completion(nil);
    }
}

- (void)captureOutput:(id)__unused output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(id)__unused connection
{
    CVImageBufferRef imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
    if (imageBuffer == NULL)
        return;

    CVPixelBufferLockBaseAddress(imageBuffer, kCVPixelBufferLock_ReadOnly);

    NSArray *detections = nil;
    int width = 0;
    int height = 0;
    if (CVPixelBufferIsPlanar(imageBuffer))
    {
        width = (int)CVPixelBufferGetWidthOfPlane(imageBuffer, 0);
        height = (int)CVPixelBufferGetHeightOfPlane(imageBuffer, 0);
        const uint8_t *baseAddress = CVPixelBufferGetBaseAddressOfPlane(imageBuffer, 0);
        size_t bytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(imageBuffer, 0);
        detections = [_detector detectInGrayscalePixels:baseAddress width:width height:height bytesPerRow:bytesPerRow];
    }
    else
    {
        width = (int)CVPixelBufferGetWidth(imageBuffer);
        height = (int)CVPixelBufferGetHeight(imageBuffer);
        size_t bytesPerRow = CVPixelBufferGetBytesPerRow(imageBuffer);
        const uint8_t *baseAddress = CVPixelBufferGetBaseAddress(imageBuffer);
        NSMutableData *grayscaleData = [[NSMutableData alloc] initWithLength:(NSUInteger)width * (NSUInteger)height];
        uint8_t *destination = grayscaleData.mutableBytes;
        for (int y = 0; y < height; y++)
        {
            const uint8_t *source = baseAddress + y * bytesPerRow;
            uint8_t *row = destination + y * width;
            for (int x = 0; x < width; x++)
            {
                row[x] = (uint8_t)((29 * source[0] + 150 * source[1] + 77 * source[2]) >> 8);
                source += 4;
            }
        }
        detections = [_detector detectInGrayscalePixels:destination width:width height:height bytesPerRow:(size_t)width];
    }

    OGPlatformQRCodeDetection *chosenDetection = detections.count != 0 ? detections[0] : nil;
    for (OGPlatformQRCodeDetection *detection in detections)
    {
        if (_payloadFilter == nil || _payloadFilter(detection.payload))
        {
            chosenDetection = detection;
            break;
        }
    }
    CVPixelBufferUnlockBaseAddress(imageBuffer, kCVPixelBufferLock_ReadOnly);

    if (chosenDetection != nil)
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [self handleDetection:chosenDetection frameWidth:width frameHeight:height];
        });
    }
}

- (CGPoint)viewPointForFramePoint:(CGPoint)point frameWidth:(int)frameWidth frameHeight:(int)frameHeight
{
    CGRect previewBounds = _previewView.bounds;
    CGFloat previewWidth = previewBounds.size.width;
    CGFloat previewHeight = previewBounds.size.height;
    CGFloat frameWidthValue = (CGFloat)frameWidth;
    CGFloat frameHeightValue = (CGFloat)frameHeight;
    CGFloat scale = MAX(previewWidth / frameHeightValue, previewHeight / frameWidthValue);
    CGFloat scaledFrameHeight = frameHeightValue * scale;
    CGFloat scaledFrameWidth = frameWidthValue * scale;
    CGPoint converted = CGPointMake((previewWidth - scaledFrameHeight) * 0.5f + scaledFrameHeight * (1.0f - point.y / frameHeightValue), (previewHeight - scaledFrameWidth) * 0.5f + scaledFrameWidth * (1.0f - point.x / frameWidthValue));
    return [self.view convertPoint:converted fromView:_previewView];
}

- (void)handleDetection:(OGPlatformQRCodeDetection *)detection frameWidth:(int)frameWidth frameHeight:(int)frameHeight
{
    if (_finished || ![self isViewLoaded] || detection == nil)
        return;

    CGPoint corners[4];
    corners[0] = [self viewPointForFramePoint:detection.topLeft frameWidth:frameWidth frameHeight:frameHeight];
    corners[1] = [self viewPointForFramePoint:detection.topRight frameWidth:frameWidth frameHeight:frameHeight];
    corners[2] = [self viewPointForFramePoint:detection.bottomRight frameWidth:frameWidth frameHeight:frameHeight];
    corners[3] = [self viewPointForFramePoint:detection.bottomLeft frameWidth:frameWidth frameHeight:frameHeight];

    CGFloat centerX = (corners[0].x + corners[1].x + corners[2].x + corners[3].x) * 0.25f;
    CGFloat centerY = (corners[0].y + corners[1].y + corners[2].y + corners[3].y) * 0.25f;
    for (int index = 0; index < 4; index++)
        corners[index] = CGPointMake(centerX + (corners[index].x - centerX) * 1.12f, centerY + (corners[index].y - centerY) * 1.12f);

    _tracking = true;
    [self applyCorners:corners animated:true];
    [_lostTimer invalidate];
    _lostTimer = [NSTimer scheduledTimerWithTimeInterval:0.6 target:self selector:@selector(trackingLost) userInfo:nil repeats:false];

    NSString *payload = detection.payload;
    if (_payloadAssembler != nil)
    {
        NSString *hint = nil;
        NSString *assembled = _payloadAssembler(payload, &hint);
        if (assembled == nil)
        {
            _frameLayer.strokeColor = TGAccentColor().CGColor;
            if (hint.length != 0 && ![_hintLabel.text isEqualToString:hint])
            {
                _hintLabel.text = hint;
                [self layoutOverlay];
            }
            return;
        }
        payload = assembled;
    }

    if (_payloadFilter != nil && !_payloadFilter(payload))
    {
        _frameLayer.strokeColor = [UIColor whiteColor].CGColor;
        [self showInvalidHint];
        return;
    }

    _finished = true;
    [_lostTimer invalidate];
    _lostTimer = nil;
    _frameLayer.strokeColor = TGAccentColor().CGColor;
    AVCaptureSession *session = _session;
    dispatch_async(_videoQueue, ^
    {
        [session stopRunning];
    });
    __weak TGQRCodeScanController *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^
    {
        TGQRCodeScanController *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_completion != nil)
            strongSelf->_completion(payload);
    });
}

- (void)showInvalidHint
{
    if (_invalidHintText.length == 0)
        return;
    [_invalidTimer invalidate];
    [UIView animateWithDuration:0.2 animations:^
    {
        self->_invalidLabel.alpha = 1.0f;
    }];
    _invalidTimer = [NSTimer scheduledTimerWithTimeInterval:2.0 target:self selector:@selector(hideInvalidHint) userInfo:nil repeats:false];
}

- (void)hideInvalidHint
{
    _invalidTimer = nil;
    [UIView animateWithDuration:0.2 animations:^
    {
        self->_invalidLabel.alpha = 0.0f;
    }];
}

- (void)trackingLost
{
    _lostTimer = nil;
    if (!_finished)
    {
        _tracking = false;
        CGPoint corners[4];
        [self defaultCorners:corners];
        [self applyCorners:corners animated:true];
    }
}

@end
