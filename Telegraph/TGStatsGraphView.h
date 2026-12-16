#import <UIKit/UIKit.h>

@class TGStatsGraph;

@interface TGStatsGraphView : UIView

@property (nonatomic, strong) TGStatsGraph *graph;
@property (nonatomic, strong) UIColor *textColor;
@property (nonatomic, strong) UIColor *gridColor;
@property (nonatomic, strong) NSString *placeholderText;

- (instancetype)initWithFrame:(CGRect)frame;
- (double)valueAt:(unsigned int)index series:(id)series;
- (void)drawText:(NSString *)text atPoint:(CGPoint)point font:(UIFont *)font color:(UIColor *)color;

+ (CGFloat)heightForGraph:(TGStatsGraph *)graph;

@end
