#import <UIKit/UIKit.h>

@class TGPresentationPallete;

@interface TGOnegramWelcomeController : UIViewController

- (instancetype)initWithPreviewWindow:(UIWindow *)previewWindow completion:(void (^)(void))completion;
- (void)dealloc;
- (void)applicationDidBecomeActive;
- (TGPresentationPallete *)pallete;
- (void)loadView;
- (void)viewWillLayoutSubviews;
- (void)viewDidAppear:(BOOL)animated;
- (NSArray *)currentSteps;
- (int)currentStep;
- (bool)currentStepAnswered;
- (bool)shapesAreBubbles;
- (NSArray *)themeClasses;
- (void)optionsForStep:(int)step values:(id *)values titles:(id *)titles;
- (int)appliedOptionIndexForStep:(int)step values:(NSArray *)values;
- (void)showStepAtIndex:(NSUInteger)stepIndex;
- (void)reloadStep;
- (bool)nightPalleteApplied;
- (bool)nightShadesAvailable;
- (bool)pureBlackApplied;
- (bool)snowAvailable;
- (void)updateDots;
- (void)layoutViews;
- (void)layoutRightColumnWithWidth:(CGFloat)width;
- (CGRect)previewContentRect;
- (CGSize)previewContentSize;
- (void)presentPreviewTransform:(CATransform3D)transform animated:(bool)animated persistent:(bool)persistent;
- (void)applyPreviewTransformAnimated:(bool)animated;
- (void)showPreviewScreen;
- (void)optionPressed:(UIButton *)button;
- (void)selectOptionAtIndex:(unsigned int)index;
- (void)swipeLeft;
- (void)swipeRight;
- (void)shiftSelectionBy:(int)delta;
- (void)shadePressed:(UIButton *)button;
- (void)snowTogglePressed;
- (void)linesTogglePressed;
- (void)nextPressed;
- (void)backPressed;
- (void)skipPressed;
- (void)finish;

@end
