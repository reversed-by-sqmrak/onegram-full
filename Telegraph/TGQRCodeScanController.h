#import <UIKit/UIKit.h>

@class OGPlatformQRCodeDetection;

@interface TGQRCodeScanController : UIViewController

@property (nonatomic, copy) NSString *(^payloadAssembler)(NSString *payload, NSString **hint);
@property (nonatomic, copy) void (^completion)(NSString *payload);
@property (nonatomic, copy) bool (^payloadFilter)(NSString *payload);

+ (bool)isAvailable;

- (instancetype)initWithTitle:(NSString *)title hint:(NSString *)hint invalidHint:(NSString *)invalidHint;
- (void)dealloc;
- (UILabel *)overlayLabelWithFont:(UIFont *)font;
- (id)overlayButtonWithTitle:(NSString *)title action:(SEL)action;
- (void)loadView;
- (void)setupCapture;
- (CGFloat)textBottom;
- (CGRect)scanFrame;
- (void)defaultCorners:(CGPoint *)corners;
- (void)applyCorners:(const CGPoint *)corners animated:(bool)animated;
- (void)layoutOverlay;
- (void)viewWillLayoutSubviews;
- (void)viewWillAppear:(BOOL)animated;
- (void)viewWillDisappear:(BOOL)animated;
- (void)viewDidDisappear:(BOOL)animated;
- (BOOL)prefersStatusBarHidden;
- (BOOL)shouldAutorotate;
- (NSUInteger)supportedInterfaceOrientations;
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)interfaceOrientation;
- (void)setTorchEnabled:(bool)enabled;
- (void)torchPressed;
- (void)cancelPressed;
- (void)captureOutput:(id)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(id)connection;
- (CGPoint)viewPointForFramePoint:(CGPoint)point frameWidth:(int)frameWidth frameHeight:(int)frameHeight;
- (void)handleDetection:(OGPlatformQRCodeDetection *)detection frameWidth:(int)frameWidth frameHeight:(int)frameHeight;
- (void)showInvalidHint;
- (void)hideInvalidHint;
- (void)trackingLost;

@end
