#import "TGStatsGraph.h"

#import "TGStatsGraphSeries.h"

static UIColor *TGStatsGraphColorFromString(NSString *value)
{
    if (value == nil)
        return [UIColor colorWithRed:0.2f green:0.55f blue:0.9f alpha:1.0f];
    
    NSRange range = [value rangeOfString:@"#" options:NSBackwardsSearch];
    NSString *hexString = range.location == NSNotFound ? value : [value substringFromIndex:range.location + 1];
    unsigned int colorValue = 0;
    if (hexString.length == 6)
    {
        NSScanner *scanner = [NSScanner scannerWithString:hexString];
        if ([scanner scanHexInt:&colorValue])
        {
            return [UIColor colorWithRed:((colorValue >> 16) & 0xff) / 255.0f green:((colorValue >> 8) & 0xff) / 255.0f blue:(colorValue & 0xff) / 255.0f alpha:1.0f];
        }
    }
    return [UIColor colorWithRed:0.2f green:0.55f blue:0.9f alpha:1.0f];
}

@implementation TGStatsGraph

+ (TGStatsGraph *)graphWithJSON:(NSString *)json
{
    NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
    if (data == nil)
        return nil;
    
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![root isKindOfClass:[NSDictionary class]])
        return nil;
    
    NSDictionary *dictionary = (NSDictionary *)root;
    id columns = dictionary[@"columns"];
    id types = dictionary[@"types"];
    id names = dictionary[@"names"];
    id colors = dictionary[@"colors"];
    if (![columns isKindOfClass:[NSArray class]] || ![types isKindOfClass:[NSDictionary class]])
        return nil;
    
    TGStatsGraph *graph = [[TGStatsGraph alloc] init];
    NSMutableArray *series = [[NSMutableArray alloc] init];
    
    for (id columnObject in (NSArray *)columns)
    {
        if (![columnObject isKindOfClass:[NSArray class]])
            continue;
        
        NSArray *column = (NSArray *)columnObject;
        if (column.count == 0 || ![column[0] isKindOfClass:[NSString class]])
            continue;
        
        NSString *key = column[0];
        NSArray *values = [column subarrayWithRange:NSMakeRange(1, column.count - 1)];
        
        id typeObject = types[key];
        NSString *type = [typeObject isKindOfClass:[NSString class]] ? typeObject : @"line";
        if ([type isEqualToString:@"x"])
        {
            graph->_xValues = values;
            continue;
        }
        
        id nameObject = key;
        if ([names isKindOfClass:[NSDictionary class]])
        {
            id value = names[key];
            if ([value isKindOfClass:[NSString class]])
                nameObject = value;
        }
        
        id colorObject = @"";
        if ([colors isKindOfClass:[NSDictionary class]])
        {
            id value = colors[key];
            if ([value isKindOfClass:[NSString class]])
                colorObject = value;
        }
        
        int seriesType = 0;
        if ([type isEqualToString:@"bar"])
            seriesType = 1;
        else if ([type isEqualToString:@"area"])
            seriesType = 2;
        else if ([type isEqualToString:@"step"])
            seriesType = 3;
        
        TGStatsGraphSeries *seriesItem = [[TGStatsGraphSeries alloc] initWithName:nameObject color:TGStatsGraphColorFromString(colorObject) values:values type:seriesType];
        [series addObject:seriesItem];
    }
    
    graph->_series = series;
    
    id percentage = dictionary[@"percentage"];
    if ([percentage respondsToSelector:@selector(boolValue)])
        graph->_percentage = [percentage boolValue];
    
    id stacked = dictionary[@"stacked"];
    if ([stacked respondsToSelector:@selector(boolValue)])
        graph->_stacked = [stacked boolValue];
    
    id yScaled = dictionary[@"y_scaled"];
    if ([yScaled respondsToSelector:@selector(boolValue)])
        graph->_yScaled = [yScaled boolValue];
    
    if (graph->_xValues.count >= 2)
    {
        double first = [graph->_xValues[0] doubleValue];
        double second = [graph->_xValues[1] doubleValue];
        graph->_hourly = second - first < 86399999.0;
    }
    
    if (graph->_xValues.count == 0 || series.count == 0)
        return nil;
    return graph;
}

- (int)type
{
    TGStatsGraphSeries *series = (TGStatsGraphSeries *)[_series firstObject];
    return series != nil ? series.type : 0;
}

+ (NSString *)compactValueString:(double)value
{
    double absolute = fabs(value);
    if (absolute >= 1000000.0)
        return [NSString stringWithFormat:@"%.1fM", value / 1000000.0];
    if (absolute >= 10000.0)
        return [NSString stringWithFormat:@"%.0fK", value / 1000.0];
    if (absolute >= 1000.0)
        return [NSString stringWithFormat:@"%.1fK", value / 1000.0];
    if (absolute - floor(absolute) <= 0.01)
        return [NSString stringWithFormat:@"%.0f", value];
    return [NSString stringWithFormat:@"%.1f", value];
}

+ (NSString *)valueString:(double)value
{
    double rounded = round(value);
    if (fabs(value - rounded) <= 0.01)
    {
        static NSNumberFormatter *formatter = nil;
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^
        {
            formatter = [[NSNumberFormatter alloc] init];
            formatter.numberStyle = NSNumberFormatterDecimalStyle;
        });
        return [formatter stringFromNumber:[NSNumber numberWithLongLong:(long long)rounded]];
    }
    return [NSString stringWithFormat:@"%.1f", value];
}

+ (NSString *)valueString:(double)value previous:(double)previous
{
    double difference = value - previous;
    double absolute = fabs(difference);
    if (absolute >= 0.01)
    {
        NSString *percent = @"";
        if (previous > 0.0)
            percent = [NSString stringWithFormat:@" (%.1f%%)", absolute / previous * 100.0];
        NSString *sign = difference > 0.0 ? @"+" : @"−";
        return [NSString stringWithFormat:@"%@  %@%@%@", [self valueString:value], sign, [self compactValueString:absolute], percent];
    }
    return [self valueString:value];
}

@end
