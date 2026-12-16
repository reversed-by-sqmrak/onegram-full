#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@class TGStatsGraphSeries;

@interface TGStatsGraph : NSObject

@property (nonatomic, strong, readonly) NSArray *xValues;
@property (nonatomic, strong, readonly) NSArray *series;
@property (nonatomic, readonly) bool percentage;
@property (nonatomic, readonly) bool stacked;
@property (nonatomic, readonly) bool yScaled;
@property (nonatomic, readonly) bool hourly;

- (int)type;

+ (TGStatsGraph *)graphWithJSON:(NSString *)json;
+ (NSString *)compactValueString:(double)value;
+ (NSString *)valueString:(double)value;
+ (NSString *)valueString:(double)value previous:(double)previous;

@end
