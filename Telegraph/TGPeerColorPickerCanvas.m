#import "TGPeerColorPickerCanvas.h"

#import "TGPeerColorOption.h"

static UIColor *TGPeerColorPickerColorFromNumber(NSNumber *number)
{
    uint32_t value = (uint32_t)[number intValue];
    return [UIColor colorWithRed:((value >> 16) & 0xff) / 255.0f green:((value >> 8) & 0xff) / 255.0f blue:(value & 0xff) / 255.0f alpha:1.0f];
}

static int TGPeerColorPickerRowsForWidth(CGFloat width)
{
    int rows = (int)floorf((width - 22.0f) / 48.0f);
    return rows > 1 ? rows : 1;
}

@implementation TGPeerColorPickerCanvas

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.opaque = NO;
        self.backgroundColor = [UIColor clearColor];
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (CGFloat)spacing
{
    int rows = TGPeerColorPickerRowsForWidth(self.bounds.size.width);
    if (rows >= 2)
        return floorf((self.bounds.size.height - 30.0f - rows * 24.0f) / (rows - 1));
    return 8.0f;
}

- (CGRect)frameForIndex:(NSUInteger)index
{
    int rows = TGPeerColorPickerRowsForWidth(self.bounds.size.width);
    int row = (int)(index / (NSUInteger)rows);
    int column = (int)(index % (NSUInteger)rows);
    CGFloat spacing = [self spacing];
    return CGRectMake(column * (spacing + 10.0f) + 15.0f, row * 50.0f + 12.0f, 40.0f, 40.0f);
}

- (void)drawLockInContext:(CGContextRef)context center:(CGPoint)center
{
    CGContextSetFillColorWithColor(context, [UIColor whiteColor].CGColor);
    CGContextFillRect(context, CGRectMake(center.x - 5.0f, center.y - 1.0f, 10.0f, 8.0f));
    
    CGContextSetStrokeColorWithColor(context, [UIColor whiteColor].CGColor);
    CGContextSetLineWidth(context, 1.8f);
    CGContextAddArc(context, center.x, center.y - 2.0f, 3.2f, (CGFloat)M_PI, 0.0f, 0);
    CGContextAddLineToPoint(context, center.x + 3.2f, center.y);
    CGContextMoveToPoint(context, center.x - 3.2f, center.y - 2.0f);
    CGContextAddLineToPoint(context, center.x - 3.2f, center.y);
    CGContextStrokePath(context);
}

- (void)drawRect:(CGRect)rect
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    NSUInteger index = 0;
    for (TGPeerColorOption *option in _options)
    {
        CGRect optionRect = [self frameForIndex:index++];
        NSArray *colors = [option colorsForDark:_dark];
        if (colors.count == 0)
            continue;
        
        bool selected = option.colorId == _selectedColorId;
        CGRect innerRect = optionRect;
        if (selected)
        {
            innerRect = CGRectInset(optionRect, 5.0f, 5.0f);
            CGContextSetStrokeColorWithColor(context, TGPeerColorPickerColorFromNumber(colors[0]).CGColor);
            CGContextSetLineWidth(context, 2.0f);
            CGContextStrokeEllipseInRect(context, CGRectInset(optionRect, 1.0f, 1.0f));
        }
        
        CGContextSaveGState(context);
        CGContextAddEllipseInRect(context, innerRect);
        CGContextClip(context);
        
        CGContextSetFillColorWithColor(context, TGPeerColorPickerColorFromNumber(colors[0]).CGColor);
        CGContextFillRect(context, innerRect);
        
        if (colors.count >= 2)
        {
            CGContextSetFillColorWithColor(context, TGPeerColorPickerColorFromNumber(colors[1]).CGColor);
            CGContextMoveToPoint(context, CGRectGetMaxX(innerRect), CGRectGetMinY(innerRect));
            CGContextAddLineToPoint(context, CGRectGetMaxX(innerRect), CGRectGetMaxY(innerRect));
            CGContextAddLineToPoint(context, CGRectGetMinX(innerRect), CGRectGetMaxY(innerRect));
            CGContextClosePath(context);
            CGContextFillPath(context);
        }
        
        if (colors.count >= 3)
        {
            CGFloat side = innerRect.size.width * 0.42f;
            CGContextTranslateCTM(context, CGRectGetMidX(innerRect), CGRectGetMidY(innerRect));
            CGContextRotateCTM(context, (CGFloat)M_PI_4);
            CGContextSetFillColorWithColor(context, TGPeerColorPickerColorFromNumber(colors[2]).CGColor);
            CGContextFillRect(context, CGRectMake(-side * 0.5f, -side * 0.5f, side, side));
        }
        
        CGContextRestoreGState(context);
        
        if ([option minLevelForBroadcast:_broadcast] > _currentLevel && !selected)
        {
            CGRect lockRect = CGRectMake(CGRectGetMaxX(optionRect) - 16.0f, CGRectGetMaxY(optionRect) - 16.0f, 18.0f, 18.0f);
            CGContextSetFillColorWithColor(context, _backgroundFillColor.CGColor);
            CGContextFillEllipseInRect(context, CGRectInset(lockRect, -1.5f, -1.5f));
            CGContextSetFillColorWithColor(context, [UIColor colorWithRed:0.5568628f green:0.5568628f blue:0.5764706f alpha:1.0f].CGColor);
            CGContextFillEllipseInRect(context, lockRect);
            [self drawLockInContext:context center:CGPointMake(CGRectGetMidX(lockRect), CGRectGetMidY(lockRect))];
        }
    }
}

@end
