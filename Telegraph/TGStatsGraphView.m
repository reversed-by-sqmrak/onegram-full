#import "TGStatsGraphView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGStatsGraph.h"

#import "TGStatsGraphSeries.h"

static NSDateFormatter *TGStatsGraphViewDateFormatter(bool hourly)
{
    static NSDateFormatter *dayFormatter = nil;
    static NSDateFormatter *hourFormatter = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        dayFormatter = [[NSDateFormatter alloc] init];
        dayFormatter.dateFormat = @"d MMM";
        hourFormatter = [[NSDateFormatter alloc] init];
        hourFormatter.dateFormat = @"HH:mm";
    });
    return hourly ? hourFormatter : dayFormatter;
}

@implementation TGStatsGraphView

+ (CGFloat)heightForGraph:(TGStatsGraph *)graph
{
    NSUInteger rows = (graph.series.count + 1) / 2;
    return rows * 20.0f + 206.0f + 8.0f;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)setGraph:(TGStatsGraph *)graph
{
    _graph = graph;
    [self setNeedsDisplay];
}

- (void)setPlaceholderText:(NSString *)placeholderText
{
    _placeholderText = placeholderText;
    [self setNeedsDisplay];
}

- (double)valueAt:(unsigned int)index series:(id)series
{
    NSArray *values = [series values];
    if (values.count <= index)
        return 0.0;
    id value = values[index];
    if ([value respondsToSelector:@selector(doubleValue)])
        return [value doubleValue];
    return 0.0;
}

- (void)drawText:(NSString *)text atPoint:(CGPoint)point font:(UIFont *)font color:(UIColor *)color
{
    [color set];
    if (text != nil)
        [text drawAtPoint:point withFont:font];
}

- (void)drawRect:(CGRect)rect
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    UIFont *labelFont = TGSystemFontOfSize(10.0f);
    UIColor *textColor = _textColor != nil ? _textColor : [UIColor grayColor];
    UIColor *gridColor = _gridColor != nil ? _gridColor : [UIColor colorWithWhite:0.85f alpha:1.0f];
    
    if (_graph == nil)
    {
        NSString *placeholderText = _placeholderText != nil ? _placeholderText : @"";
        UIFont *font = TGSystemFontOfSize(14.0f);
        CGSize textSize = [placeholderText sizeWithFont:font];
        CGFloat x = floorf((self.bounds.size.width - textSize.width) * 0.5f);
        CGFloat y = floorf((160.0f - textSize.height) * 0.5f + 10.0f);
        [self drawText:placeholderText atPoint:CGPointMake(x, y) font:font color:textColor];
        return;
    }
    
    NSArray *xValues = _graph.xValues;
    NSUInteger count = xValues.count;
    if (count == 0)
        return;
    
    CGRect graphRect = CGRectMake(12.0f, 10.0f, self.bounds.size.width - 24.0f, 160.0f);
    int graphType = [_graph type];
    bool percentage = _graph.percentage || graphType == 2;
    CGFloat maxValue = 1.0f;
    if (percentage)
    {
        maxValue = 100.0f;
    }
    else if (_graph.stacked || graphType == 1)
    {
        CGFloat max = 0.0f;
        for (NSUInteger i = 0; i < count; i++)
        {
            CGFloat total = 0.0f;
            for (TGStatsGraphSeries *series in _graph.series)
                total += (CGFloat)[self valueAt:(unsigned int)i series:series];
            if (max < total)
                max = total;
        }
        if (max > 0.0f)
            maxValue = max;
    }
    else
    {
        CGFloat max = 0.0f;
        for (TGStatsGraphSeries *series in _graph.series)
        {
            for (NSUInteger i = 0; i < count; i++)
            {
                CGFloat value = (CGFloat)[self valueAt:(unsigned int)i series:series];
                if (max < value)
                    max = value;
            }
        }
        if (max > 0.0f)
            maxValue = max;
    }
    
    CGContextSetLineWidth(context, 0.5f);
    CGContextSetStrokeColorWithColor(context, gridColor.CGColor);
    for (int row = 0; row < 5; row++)
    {
        CGFloat gridY = CGRectGetMaxY(graphRect) - row * 40.0f;
        CGContextMoveToPoint(context, CGRectGetMinX(graphRect), gridY);
        CGContextAddLineToPoint(context, CGRectGetMaxX(graphRect), gridY);
        CGContextStrokePath(context);
        
        NSString *label = percentage ? [NSString stringWithFormat:@"%d%%", 25 * row] : [TGStatsGraph compactValueString:maxValue * row * 0.25];
        [self drawText:label atPoint:CGPointMake(12.0f, gridY - 13.0f) font:labelFont color:textColor];
    }
    
    CGFloat step = count >= 2 ? graphRect.size.width / (CGFloat)(count - 1) : 0.0f;
    CGFloat (^xForIndex)(NSUInteger) = ^CGFloat(NSUInteger index)
    {
        if (count < 2)
            return CGRectGetMidX(graphRect);
        return graphRect.origin.x + index * step;
    };
    CGFloat (^yForValue)(double, double) = ^CGFloat(double value, double maximum)
    {
        return CGRectGetMaxY(graphRect) - value / maximum * graphRect.size.height;
    };
    
    if (graphType == 1)
    {
        CGFloat slotWidth = graphRect.size.width / (CGFloat)count;
        CGFloat barWidth = slotWidth * 0.8f;
        if (barWidth <= 1.0f)
            barWidth = 1.0f;
        CGFloat barOffset = (slotWidth - barWidth) * 0.5f;
        for (NSUInteger m = 0; m < count; m++)
        {
            CGFloat cumulative = 0.0f;
            CGFloat x = barOffset + m * slotWidth + 12.0f;
            for (TGStatsGraphSeries *series in _graph.series)
            {
                CGFloat value = (CGFloat)[self valueAt:(unsigned int)m series:series];
                CGFloat next = cumulative + value;
                CGFloat top = yForValue(next, maxValue);
                CGFloat bottom = yForValue(cumulative, maxValue);
                CGContextSetFillColorWithColor(context, [series color].CGColor);
                CGContextFillRect(context, CGRectMake(x, top, barWidth, bottom - top));
                cumulative = next;
            }
        }
    }
    else if (percentage)
    {
        CGFloat *totals = (CGFloat *)calloc(count, sizeof(CGFloat));
        for (NSUInteger i = 0; i < count; i++)
        {
            for (TGStatsGraphSeries *series in _graph.series)
                totals[i] += (CGFloat)[self valueAt:(unsigned int)i series:series];
        }
        
        CGFloat *accumulated = (CGFloat *)calloc(count, sizeof(CGFloat));
        for (TGStatsGraphSeries *series in _graph.series)
        {
            CGMutablePathRef path = CGPathCreateMutable();
            for (NSUInteger i = 0; i < count; i++)
            {
                CGFloat percent = totals[i] > 0.0f ? (CGFloat)[self valueAt:(unsigned int)i series:series] / totals[i] * 100.0f : 0.0f;
                CGFloat y = yForValue(accumulated[i] + percent, 100.0f);
                CGFloat x = xForIndex(i);
                if (i != 0)
                    CGPathAddLineToPoint(path, NULL, x, y);
                else
                    CGPathMoveToPoint(path, NULL, x, y);
            }
            for (NSInteger i = (NSInteger)count - 1; i >= 0; i--)
            {
                CGFloat y = yForValue(accumulated[i], 100.0f);
                CGPathAddLineToPoint(path, NULL, xForIndex((NSUInteger)i), y);
            }
            CGPathCloseSubpath(path);
            CGContextAddPath(context, path);
            CGContextSetFillColorWithColor(context, [series color].CGColor);
            CGContextFillPath(context);
            CGPathRelease(path);
            
            for (NSUInteger i = 0; i < count; i++)
            {
                CGFloat percent = totals[i] > 0.0f ? (CGFloat)[self valueAt:(unsigned int)i series:series] / totals[i] * 100.0f : 0.0f;
                accumulated[i] += percent;
            }
        }
        free(accumulated);
        free(totals);
    }
    else
    {
        CGContextSetLineWidth(context, 2.0f);
        CGContextSetLineJoin(context, kCGLineJoinRound);
        for (TGStatsGraphSeries *series in _graph.series)
        {
            CGFloat seriesMax = maxValue;
            if (_graph.yScaled)
            {
                CGFloat max = 0.0f;
                for (NSUInteger i = 0; i < count; i++)
                {
                    CGFloat value = (CGFloat)[self valueAt:(unsigned int)i series:series];
                    if (max < value)
                        max = value;
                }
                seriesMax = max > 0.0f ? max : 1.0f;
            }
            
            CGContextBeginPath(context);
            for (NSUInteger i = 0; i < count; i++)
            {
                CGFloat value = (CGFloat)[self valueAt:(unsigned int)i series:series];
                CGFloat x = xForIndex(i);
                CGFloat y = yForValue(value, seriesMax);
                if (i != 0)
                {
                    if ([series type] == 3)
                    {
                        CGFloat previous = (CGFloat)[self valueAt:(unsigned int)(i - 1) series:series];
                        CGContextAddLineToPoint(context, x, yForValue(previous, seriesMax));
                    }
                    CGContextAddLineToPoint(context, x, y);
                }
                else
                {
                    CGContextMoveToPoint(context, x, y);
                }
            }
            CGContextSetStrokeColorWithColor(context, [series color].CGColor);
            CGContextStrokePath(context);
        }
    }
    
    NSUInteger labelCount = count < 5 ? count : 5;
    NSDateFormatter *formatter = TGStatsGraphViewDateFormatter(_graph.hourly);
    for (NSUInteger i = 0; i < labelCount; i++)
    {
        NSUInteger index = labelCount >= 2 ? (i * (count - 1)) / (labelCount - 1) : 0;
        double timestamp = [xValues[index] doubleValue];
        NSDate *date = [NSDate dateWithTimeIntervalSince1970:timestamp / 1000.0];
        NSString *label = [formatter stringFromDate:date];
        CGSize labelSize = [label sizeWithFont:labelFont];
        CGFloat x = xForIndex(index) - labelSize.width * 0.5f;
        CGFloat maxX = CGRectGetMaxX(graphRect) - labelSize.width;
        if (maxX < x)
            x = maxX;
        if (x <= 12.0f)
            x = 12.0f;
        [self drawText:label atPoint:CGPointMake(x, CGRectGetMaxY(graphRect) + 5.0f) font:labelFont color:textColor];
    }
    
    UIFont *legendFont = TGSystemFontOfSize(13.0f);
    CGFloat halfWidth = (self.bounds.size.width - 24.0f) * 0.5f;
    NSUInteger seriesIndex = 0;
    for (TGStatsGraphSeries *series in _graph.series)
    {
        CGContextSetFillColorWithColor(context, [series color].CGColor);
        CGFloat columnX = halfWidth * (seriesIndex & 1) + 12.0f;
        CGFloat rowY = (seriesIndex >> 1) * 20.0f + 198.0f;
        CGContextFillEllipseInRect(context, CGRectMake(columnX, rowY + 5.0f, 8.0f, 8.0f));
        [textColor set];
        NSString *name = [series name];
        if (name != nil)
            [name drawInRect:CGRectMake(columnX + 14.0f, rowY, halfWidth - 18.0f, 20.0f) withFont:legendFont lineBreakMode:NSLineBreakByTruncatingTail];
        seriesIndex++;
    }
}

@end
