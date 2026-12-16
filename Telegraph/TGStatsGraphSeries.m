#import "TGStatsGraphSeries.h"

@implementation TGStatsGraphSeries

- (instancetype)initWithName:(NSString *)name color:(UIColor *)color values:(NSArray *)values type:(int)type
{
    self = [super init];
    if (self != nil)
    {
        _name = name;
        _color = color;
        _values = values;
        _type = type;
    }
    return self;
}

@end
