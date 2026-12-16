#import <UIKit/UIKit.h>

@interface TGLoginQRController : UIViewController

- (instancetype)init;
- (void)dealloc;
- (UILabel *)labelWithFont:(UIFont *)font color:(UIColor *)color;
- (void)loadView;
- (CGFloat)topInset;
- (void)layoutViews;
- (void)viewWillLayoutSubviews;
- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)interfaceOrientation duration:(NSTimeInterval)duration;
- (void)viewWillAppear:(BOOL)animated;
- (void)updateCancelAddingAccountButton;
- (void)cancelAddingAccountPressed;
- (void)viewDidAppear:(BOOL)animated;
- (void)viewWillDisappear:(BOOL)animated;
- (void)renderToken:(NSData *)token animated:(bool)animated;
- (void)setStatusText:(NSString *)text;
- (void)scheduleRefreshAtExpires:(int)expires;
- (void)refreshTimerFired;
- (void)refreshLoginToken;
- (void)completeRequestWithToken:(NSData *)token expires:(int)expires authorized:(bool)authorized errorText:(NSString *)errorText;
- (void)onegramCoreButtonPressed;
- (void)onegramCoreStateChanged:(NSNotification *)notification;
- (void)phoneButtonPressed;

@end
