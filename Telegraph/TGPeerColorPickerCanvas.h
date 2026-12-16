#import <UIKit/UIKit.h>

@class TGPeerColorOption;

@interface TGPeerColorPickerCanvas : UIView

@property (nonatomic, strong) NSArray *options;
@property (nonatomic) int selectedColorId;
@property (nonatomic) int currentLevel;
@property (nonatomic) bool broadcast;
@property (nonatomic, strong) UIColor *backgroundFillColor;
@property (nonatomic) bool dark;

- (CGFloat)spacing;
- (CGRect)frameForIndex:(NSUInteger)index;
- (void)drawLockInContext:(CGContextRef)context center:(CGPoint)center;

@end
