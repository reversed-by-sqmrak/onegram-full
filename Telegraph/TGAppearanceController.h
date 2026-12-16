#import "TGCollectionMenuController.h"

@class TGPresentationPallete;
@class TGCollectionMenuController;

@interface TGAppearanceController : TGCollectionMenuController

+ (NSArray *)previewMessages;
+ (void)applyPallete:(TGPresentationPallete *)pallete;

- (void)setPallete:(TGPresentationPallete *)pallete;
- (void)pushSettingsPage:(TGCollectionMenuController *)controller;
- (void)bubblesPressed;
- (void)avatarsPressed;
- (void)emojiAndStickersPressed;
- (void)appIconPressed;

@end
