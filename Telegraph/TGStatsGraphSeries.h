#import <UIKit/UIKit.h>

@interface TGStatsGraphSeries : NSObject

@property (nonatomic, strong, readonly) NSString *name;
@property (nonatomic, strong, readonly) UIColor *color;
@property (nonatomic, strong, readonly) NSArray *values;
@property (nonatomic, readonly) int type;

- (instancetype)initWithName:(NSString *)name color:(UIColor *)color values:(NSArray *)values type:(int)type;

@end
