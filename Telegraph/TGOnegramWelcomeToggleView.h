#import <UIKit/UIKit.h>

@class TGPresentationPallete;

@interface TGOnegramWelcomeToggleView : UIControl

@property (nonatomic, readonly) bool on;

- (instancetype)initWithIcon:(int)icon title:(NSString *)title pallete:(TGPresentationPallete *)pallete;
- (void)applyState;
- (void)setOn:(bool)on animated:(bool)animated;
- (void)setDisabledCaption:(NSString *)caption;
- (void)setEnabled:(bool)enabled animated:(bool)animated;

@end
