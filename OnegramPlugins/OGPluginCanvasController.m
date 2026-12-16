#import "OGPluginCanvasController.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include <stdlib.h>

#import "OGCanvasPreview.h"
#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

static UIImage *OGCanvasToolArrowImage(BOOL right)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(26.0, 26.0), NO, 0.0);
    CGContextRef context = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setStroke];
    CGContextSetLineWidth(context, 2.5);
    CGContextSetLineCap(context, kCGLineCapRound);
    CGContextSetLineJoin(context, kCGLineJoinRound);
    if (right)
    {
        CGContextMoveToPoint(context, 18.0, 7.0);
        CGContextAddLineToPoint(context, 23.0, 12.0);
        CGContextAddLineToPoint(context, 18.0, 17.0);
        CGContextMoveToPoint(context, 23.0, 12.0);
        CGContextAddLineToPoint(context, 11.0, 12.0);
        CGContextAddCurveToPoint(context, 4.0, 12.0, 4.0, 20.0, 11.0, 20.0);
    }
    else
    {
        CGContextMoveToPoint(context, 8.0, 7.0);
        CGContextAddLineToPoint(context, 3.0, 12.0);
        CGContextAddLineToPoint(context, 8.0, 17.0);
        CGContextMoveToPoint(context, 3.0, 12.0);
        CGContextAddLineToPoint(context, 15.0, 12.0);
        CGContextAddCurveToPoint(context, 22.0, 12.0, 22.0, 20.0, 15.0, 20.0);
    }
    CGContextStrokePath(context);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

@implementation OGPluginCanvasController

- (void)loadView
{
    UIView *view = [[UIView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [view setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
    [view setBackgroundColor:[UIColor colorWithWhite:0.08 alpha:1.0]];
    [self setView:view];
    OGPluginCanvasPad *pad = [[OGPluginCanvasPad alloc] initWithFrame:view.bounds];
    [self setPad:pad];
    [pad setIdentifier:[self identifier]];
    [view addSubview:pad];
    UILabel *statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    [self setStatusLabel:statusLabel];
    [statusLabel setBackgroundColor:[UIColor clearColor]];
    [statusLabel setTextColor:[UIColor colorWithWhite:0.82 alpha:1.0]];
    [statusLabel setFont:[UIFont systemFontOfSize:11.0]];
    [statusLabel setTextAlignment:UITextAlignmentCenter];
    [view addSubview:statusLabel];
    UIScrollView *swatches = [[UIScrollView alloc] initWithFrame:CGRectZero];
    [self setSwatches:swatches];
    [swatches setShowsHorizontalScrollIndicator:NO];
    [view addSubview:swatches];
    UIView *customSwatches = [[UIView alloc] initWithFrame:CGRectZero];
    [self setCustomSwatches:customSwatches];
    [view addSubview:customSwatches];
    UIScrollView *guideSwatches = [[UIScrollView alloc] initWithFrame:CGRectZero];
    [self setGuideSwatches:guideSwatches];
    [guideSwatches setBackgroundColor:[UIColor colorWithWhite:0.1 alpha:0.85]];
    [[guideSwatches layer] setCornerRadius:8.0];
    [guideSwatches setShowsVerticalScrollIndicator:NO];
    [view addSubview:guideSwatches];
    UIButton *guideToggle = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    [self setGuideToggle:guideToggle];
    [guideToggle addTarget:self action:@selector(toggleGuide) forControlEvents:UIControlEventTouchUpInside];
    [view addSubview:guideToggle];
    [pad setCanvasDelegate:(id<OGPluginCanvasPadDelegate>)self];
    UIView *toolbar = [[UIView alloc] initWithFrame:CGRectZero];
    [self setToolbar:toolbar];
    [toolbar setBackgroundColor:[UIColor colorWithWhite:0.15 alpha:1.0]];
    [view addSubview:toolbar];
    NSArray *labels = [self labels];
    for (NSUInteger index = 0; index < [labels count]; index++)
    {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        [button setTitle:[labels objectAtIndexedSubscript:index] forState:UIControlStateNormal];
        [button setTag:(NSInteger)index];
        [[button titleLabel] setFont:[UIFont boldSystemFontOfSize:12.0]];
        BOOL arrow = index == 4 || ([labels count] >= 7 && index == 5);
        if (arrow)
        {
            [button setTitle:nil forState:UIControlStateNormal];
            [button setImage:OGCanvasToolArrowImage(index == 5) forState:UIControlStateNormal];
        }
        [button addTarget:self action:@selector(selectTool:) forControlEvents:UIControlEventTouchUpInside];
        [toolbar addSubview:button];
    }
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGRect bounds = [self view].bounds;
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;
    CGFloat customHeight = (width - 12.0) * 0.375;
    CGFloat padY = customHeight + 106.0;
    [[self pad] setFrame:CGRectMake(0.0, padY, width, MAX(height - padY - 56.0, 1.0))];
    [[self statusLabel] setFrame:CGRectMake(6.0, 42.0, width - 12.0, 18.0)];
    [[self swatches] setFrame:CGRectMake(0.0, 60.0, width, 46.0)];
    [[self customSwatches] setFrame:CGRectMake(0.0, 106.0, width, customHeight)];
    [[self toolbar] setFrame:CGRectMake(0.0, height - 56.0, width, 56.0)];
    CGFloat buttonWidth = MAX((width - 82.0) * 0.5, 40.0);
    [[self shopButton] setFrame:CGRectMake(70.0, 4.0, buttonWidth, 36.0)];
    [[self overlayButton] setFrame:CGRectMake(70.0 + buttonWidth, 4.0, buttonWidth, 36.0)];
    CGFloat padMaxY = CGRectGetMaxY([[self pad] frame]);
    CGFloat ownerWidth = MAX(width - 16.0, 1.0);
    [[self ownerPanel] setFrame:CGRectMake(8.0, MAX(padMaxY - 94.0, 110.0), ownerWidth, 90.0)];
    CGFloat labelWidth = MAX([[self ownerPanel] bounds].size.width - 20.0, 1.0);
    [[self ownerLabel] setFrame:CGRectMake(10.0, 7.0, labelWidth, 45.0)];
    [[self ownerBlock] setFrame:CGRectMake(10.0, 54.0, labelWidth, 32.0)];
    [[self guideToggle] setFrame:CGRectMake(width - 43.0, padY + 4.0, 38.0, 38.0)];
    [[self guideSwatches] setFrame:CGRectMake(width - 62.0, padY + 45.0, 57.0, MAX(padMaxY - padY - 49.0, 1.0))];
    CGFloat cellWidth = (width - 12.0) * 0.125;
    CGFloat cellHeight = (height - 12.0) * 0.125;
    for (UIView *subview in [[self customSwatches] subviews])
    {
        NSInteger tag = [subview tag];
        [subview setFrame:CGRectMake(cellWidth * (tag % 8) + 8.0, cellHeight * (tag / 8) + 2.0, cellWidth - 4.0, cellWidth - 4.0)];
    }
    NSUInteger toolbarCount = [[[self toolbar] subviews] count];
    CGFloat step = width / (CGFloat)(toolbarCount > 1 ? toolbarCount : 1);
    NSUInteger index = 0;
    for (UIView *subview in [[self toolbar] subviews])
    {
        [subview setFrame:CGRectMake(step * (CGFloat)index, 0.0, step, 56.0)];
        index++;
    }
}

- (void)refreshSwatches
{
    NSArray *oldSwatches = [[[self swatches] subviews] copy];
    for (UIView *subview in oldSwatches)
        [subview removeFromSuperview];
    NSArray *palette = [[self pad] palette];
    for (NSUInteger index = 0; index < [palette count]; index++)
    {
        unsigned int value = [[palette objectAtIndexedSubscript:index] unsignedIntValue];
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        [button setFrame:CGRectMake(7.0 + 42.0 * (CGFloat)index, 6.0, 34.0, 34.0)];
        if (value != 0)
        {
            CGFloat red = (CGFloat)((value >> 16) & 0xFF) / 255.0;
            CGFloat green = (CGFloat)((value >> 8) & 0xFF) / 255.0;
            CGFloat blue = (CGFloat)(value & 0xFF) / 255.0;
            [button setBackgroundColor:[UIColor colorWithRed:red green:green blue:blue alpha:1.0]];
        }
        else
        {
            [button setBackgroundColor:[UIColor clearColor]];
            [button setTitle:@"⌫" forState:UIControlStateNormal];
        }
        [[button layer] setBorderColor:[[UIColor whiteColor] CGColor]];
        [[button layer] setBorderWidth:(index == (NSUInteger)[[self pad] color]) ? 3.0 : 0.5];
        [[button layer] setCornerRadius:6.0];
        [button setTag:(NSInteger)index];
        [button addTarget:self action:@selector(selectColor:) forControlEvents:UIControlEventTouchUpInside];
        [[self swatches] addSubview:button];
    }
    [[self swatches] setContentSize:CGSizeMake(42.0 * (CGFloat)[palette count] + 14.0, 46.0)];
    NSArray *oldCustom = [[[self customSwatches] subviews] copy];
    for (UIView *subview in oldCustom)
        [subview removeFromSuperview];
    CGFloat cell = ([[self view] bounds].size.width - 12.0) * 0.125;
    CGFloat swatchSize = cell - 4.0;
    NSMutableArray *savedColors = [self savedColors];
    for (int slot = -2; slot <= 14; slot++)
    {
        NSInteger tag = slot + 2;
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        [button setTag:tag];
        [button setFrame:CGRectMake(cell * (CGFloat)(tag % 8) + 8.0, cell * (CGFloat)(tag / 8) + 2.0, swatchSize, swatchSize)];
        BOOL filled = NO;
        unsigned int savedColor = 0;
        if (tag <= 1)
        {
            [button setBackgroundColor:[UIColor colorWithWhite:0.18 alpha:1.0]];
        }
        else if (slot >= 0 && slot < (int)[savedColors count])
        {
            savedColor = [[savedColors objectAtIndexedSubscript:(NSUInteger)slot] unsignedIntValue];
            if (savedColor != 0)
            {
                filled = YES;
                [button setBackgroundColor:[UIColor colorWithRed:(CGFloat)((savedColor >> 16) & 0xFF) / 255.0 green:(CGFloat)((savedColor >> 8) & 0xFF) / 255.0 blue:(CGFloat)(savedColor & 0xFF) / 255.0 alpha:1.0]];
            }
            else
            {
                [button setBackgroundColor:[UIColor colorWithWhite:0.18 alpha:1.0]];
            }
        }
        else
        {
            [button setBackgroundColor:[UIColor colorWithWhite:0.18 alpha:1.0]];
        }
        if (tag == 1)
            [button setTitle:@"◎" forState:UIControlStateNormal];
        else if (tag != 0 && !filled)
            [button setTitle:@"+" forState:UIControlStateNormal];
        else if (tag == 0)
            [button setTitle:@"RGB" forState:UIControlStateNormal];
        [[button titleLabel] setFont:[UIFont boldSystemFontOfSize:12.0]];
        [[button layer] setCornerRadius:6.0];
        [[button layer] setBorderColor:[UIColor colorWithWhite:0.78 alpha:1.0].CGColor];
        if (tag >= 2 && filled && [[self pad] sampledActive] && [[self pad] sampled] == savedColor)
            [[button layer] setBorderWidth:3.0];
        else
            [[button layer] setBorderWidth:0.5];
        [button addTarget:self action:@selector(selectSavedColor:) forControlEvents:UIControlEventTouchUpInside];
        if (tag >= 2)
        {
            UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(editSavedColor:)];
            [button addGestureRecognizer:hold];
        }
        [[self customSwatches] addSubview:button];
    }
}

- (void)selectColor:(id)sender
{
    [[self pad] setColor:(int)[sender tag]];
    [[self pad] setSampledActive:NO];
    [[self pad] setTool:0];
    [self refreshSwatches];
}

- (void)selectSavedColor:(id)sender
{
    if ([sender tag] == 1)
    {
        [[self pad] setTool:2];
        return;
    }
    int slot = [sender tag] != 0 ? (int)[sender tag] - 2 : [self firstEmptyColor];
    if (slot < 0)
        return;
    NSMutableArray *savedColors = [self savedColors];
    if (slot >= (int)[savedColors count])
        return;
    unsigned int value = [[savedColors objectAtIndexedSubscript:(NSUInteger)slot] unsignedIntValue];
    if ([sender tag] == 0 || value == 0)
        [self showColorEditor:slot];
    else
        [self useCustomColor:value];
}

- (int)firstEmptyColor
{
    NSMutableArray *savedColors = [self savedColors];
    for (NSUInteger index = 0; index < [savedColors count]; index++)
    {
        if ([[savedColors objectAtIndexedSubscript:index] unsignedIntValue] == 0)
            return (int)index;
    }
    return 0;
}

- (void)useCustomColor:(unsigned int)color
{
    [[self pad] setSampled:color | 0xFF000000];
    [[self pad] setSampledActive:YES];
    [[self pad] setTool:0];
    NSDictionary *event = @{
        @"id": [self identifier] != nil ? [self identifier] : @"",
        @"picked": @([[self pad] sampled])
    };
    OGPluginUIEmitCanvasEvent(event);
    [self refreshSwatches];
}

- (void)editSavedColor:(UILongPressGestureRecognizer *)gesture
{
    if ([gesture state] != UIGestureRecognizerStateBegan)
        return;
    UIView *view = [gesture view];
    if (![view isKindOfClass:[UIButton class]])
        return;
    [self showColorEditor:(int)[view tag] - 2];
}

- (id)text:(NSString *)key fallback:(NSString *)fallback
{
    id value = [[self texts] objectForKeyedSubscript:key];
    if ([value isKindOfClass:[NSString class]] && [(NSString *)value length] != 0)
        return value;
    return fallback;
}

- (void)showColorEditor:(int)slot
{
    if (slot < 0)
        return;
    NSMutableArray *savedColors = [self savedColors];
    if (slot >= (int)[savedColors count])
        return;
    [self setPaletteAlertSlot:slot];
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:[self text:@"color" fallback:@"Custom color"]
                                                    message:[self text:@"color_hint" fallback:@"RGB hex (RRGGBB)"]
                                                   delegate:self
                                          cancelButtonTitle:[self text:@"cancel" fallback:@"Cancel"]
                                          otherButtonTitles:[self text:@"save" fallback:@"Save"], nil];
    [alert setAlertViewStyle:UIAlertViewStylePlainTextInput];
    UITextField *field = [alert textFieldAtIndex:0];
    [field setAutocapitalizationType:UITextAutocapitalizationTypeAllCharacters];
    unsigned int color = [[savedColors objectAtIndexedSubscript:(NSUInteger)slot] unsignedIntValue];
    if (color != 0)
        [field setText:[NSString stringWithFormat:@"%06X", color & 0xFFFFFF]];
    else
        [field setText:@""];
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(int)buttonIndex
{
    if (buttonIndex != 1)
        return;
    NSString *text = [[[alertView textFieldAtIndex:0] text] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([text hasPrefix:@"#"])
        text = [text substringFromIndex:1];
    NSCharacterSet *invalid = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"] invertedSet];
    BOOL valid = [text length] == 6 && [text rangeOfCharacterFromSet:invalid].location == NSNotFound;
    if (valid)
    {
        unsigned int color = (unsigned int)strtoul([text UTF8String], NULL, 16) | 0xFF000000;
        int slot = [self paletteAlertSlot];
        NSMutableArray *savedColors = [self savedColors];
        if (slot >= 0 && slot < (int)[savedColors count])
        {
            [savedColors setObject:@(color) atIndexedSubscript:(NSUInteger)slot];
            NSDictionary *event = @{
                @"id": [self identifier] != nil ? [self identifier] : @"",
                @"paletteSlot": @(slot),
                @"paletteColor": @(color)
            };
            OGPluginUIEmitCanvasEvent(event);
            [self useCustomColor:color];
        }
        return;
    }
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:[self text:@"color_invalid" fallback:@"Invalid RGB"]
                                                    message:[self text:@"color_invalid_hint" fallback:@"Enter six hexadecimal digits"]
                                                   delegate:nil
                                          cancelButtonTitle:[self text:@"ok" fallback:@"OK"]
                                          otherButtonTitles:nil];
    [alert show];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    [close setFrame:CGRectMake(8.0, 4.0, 56.0, 36.0)];
    [close setTitle:@"×" forState:UIControlStateNormal];
    [close addTarget:self action:@selector(dismissCanvas) forControlEvents:UIControlEventTouchUpInside];
    [[self view] addSubview:close];
    UIButton *shop = [UIButton buttonWithType:UIButtonTypeCustom];
    [self setShopButton:shop];
    [shop setTitle:@"Shop" forState:UIControlStateNormal];
    [[shop titleLabel] setFont:[UIFont boldSystemFontOfSize:13.0]];
    [shop addTarget:self action:@selector(openShop) forControlEvents:UIControlEventTouchUpInside];
    [[self view] addSubview:shop];
    UIButton *overlay = [UIButton buttonWithType:UIButtonTypeCustom];
    [self setOverlayButton:overlay];
    [overlay setTitle:@"Overlay" forState:UIControlStateNormal];
    [[overlay titleLabel] setFont:[UIFont boldSystemFontOfSize:13.0]];
    [overlay addTarget:self action:@selector(openOverlay) forControlEvents:UIControlEventTouchUpInside];
    [[self view] addSubview:overlay];
    UIView *ownerPanel = [[UIView alloc] initWithFrame:CGRectZero];
    [self setOwnerPanel:ownerPanel];
    [ownerPanel setBackgroundColor:[UIColor colorWithWhite:0.07 alpha:0.95]];
    [[ownerPanel layer] setCornerRadius:12.0];
    [ownerPanel setHidden:YES];
    UILabel *ownerLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    [self setOwnerLabel:ownerLabel];
    [ownerLabel setNumberOfLines:2];
    [ownerLabel setFont:[UIFont systemFontOfSize:13.0]];
    [ownerLabel setTextColor:[UIColor whiteColor]];
    [ownerPanel addSubview:ownerLabel];
    UIButton *ownerBlock = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    [self setOwnerBlock:ownerBlock];
    [ownerBlock addTarget:self action:@selector(blockOwner) forControlEvents:UIControlEventTouchUpInside];
    [ownerPanel addSubview:ownerBlock];
    [[self view] addSubview:ownerPanel];
    [[self guideToggle] setHidden:YES];
    [[self guideSwatches] setHidden:YES];
}

- (void)toggleGuide
{
    [self setGuideExpanded:![self guideExpanded]];
    [[self pad] setGuideAlpha:[self guideExpanded] ? [self guideOpacity] : 0.0f];
    [[self guideSwatches] setHidden:[self guideExpanded] ? NO : YES];
    [[self guideToggle] setTitle:[self guideExpanded] ? @"◉" : @"○" forState:UIControlStateNormal];
    [[self pad] setNeedsDisplay];
}

- (void)canvasPadChanged:(OGPluginCanvasPad *)pad
{
    [self refreshGuidePalette];
}

- (void)canvasPadPickedColor:(OGPluginCanvasPad *)pad
{
    [self refreshSwatches];
}

- (void)selectGuideColor:(id)sender
{
    NSInteger tag = [sender tag];
    NSArray *guidePalette = [self guidePalette];
    if (tag < 0 || tag >= (NSInteger)[guidePalette count])
        return;
    unsigned int color = [[guidePalette objectAtIndexedSubscript:(NSUInteger)tag] unsignedIntValue];
    [self useCustomColor:color];
}

- (void)refreshGuidePalette
{
    NSArray *oldSwatches = [[[self guideSwatches] subviews] copy];
    for (UIView *subview in oldSwatches)
        [subview removeFromSuperview];
    unsigned int guideWidth = [[self pad] guideWidth];
    unsigned int guideHeight = [[self pad] guideHeight];
    NSData *guidePixels = [[self pad] guidePixels];
    NSArray *guidePalette = [self guidePalette];
    BOOL valid = guideWidth != 0 && guideHeight != 0 && [guidePixels length] == 4 * guideWidth * guideHeight && [guidePalette count] != 0;
    if (!valid)
    {
        [[self guideToggle] setHidden:YES];
        [[self guideSwatches] setHidden:YES];
        return;
    }
    [[self guideToggle] setHidden:NO];
    [[self guideSwatches] setHidden:[self guideExpanded] ? NO : YES];
    [[self guideToggle] setTitle:[self guideExpanded] ? @"◉" : @"○" forState:UIControlStateNormal];
    unsigned int paletteCount = (unsigned int)[guidePalette count];
    if (paletteCount > 64)
        paletteCount = 64;
    uint32_t palette[64];
    uint32_t counts[64];
    memset(palette, 0, sizeof(palette));
    memset(counts, 0, sizeof(counts));
    for (unsigned int index = 0; index < paletteCount; index++)
        palette[index] = [[guidePalette objectAtIndexedSubscript:index] unsignedIntValue] | 0xFF000000;
    const uint32_t *pixels = [guidePixels bytes];
    int guideX = [[self pad] guideX];
    int guideY = [[self pad] guideY];
    unsigned int side = [[self pad] side];
    unsigned int *padPixels = [[self pad] pixels];
    for (unsigned int row = 0; row < guideHeight; row++)
    {
        for (unsigned int column = 0; column < guideWidth; column++)
        {
            uint32_t pixel = pixels[row * guideWidth + column];
            if (pixel < 0x1000000)
                continue;
            int x = guideX + (int)column;
            int y = guideY + (int)row;
            uint32_t padColor = 0;
            if (x >= 0 && y >= 0 && x < (int)side && y < (int)side && padPixels != NULL)
                padColor = padPixels[x + (int)side * y];
            if (padColor != 0)
                padColor |= 0xFF000000;
            if (padColor == (pixel | 0xFF000000))
                continue;
            for (unsigned int index = 0; index < paletteCount; index++)
            {
                if (palette[index] == (pixel | 0xFF000000))
                {
                    counts[index]++;
                    break;
                }
            }
        }
    }
    for (unsigned int index = 0; index < paletteCount; index++)
    {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        [button setTag:(NSInteger)index];
        [button setFrame:CGRectMake(5.0, 5.0 + 50.0 * (CGFloat)index, 47.0, 43.0)];
        uint32_t color = palette[index];
        [button setBackgroundColor:[UIColor colorWithRed:(CGFloat)((color >> 16) & 0xFF) / 255.0 green:(CGFloat)((color >> 8) & 0xFF) / 255.0 blue:(CGFloat)(color & 0xFF) / 255.0 alpha:1.0]];
        [[button layer] setCornerRadius:5.0];
        [[button layer] setBorderWidth:1.0];
        [[button layer] setBorderColor:[[UIColor whiteColor] CGColor]];
        [button setTitle:[NSString stringWithFormat:@"%lu", (unsigned long)counts[index]] forState:UIControlStateNormal];
        [[button titleLabel] setFont:[UIFont boldSystemFontOfSize:11.0]];
        [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [[button titleLabel] setShadowColor:[UIColor blackColor]];
        [[button titleLabel] setShadowOffset:CGSizeMake(1.0, 1.0)];
        [button addTarget:self action:@selector(selectGuideColor:) forControlEvents:UIControlEventTouchUpInside];
        [[self guideSwatches] addSubview:button];
    }
    [[self guideSwatches] setContentSize:CGSizeMake(57.0, 50.0 * (CGFloat)paletteCount + 5.0)];
}

- (void)openShop
{
    NSDictionary *event = @{
        @"id": [self identifier] != nil ? [self identifier] : @"",
        @"shop": @YES
    };
    OGPluginUIEmitCanvasEvent(event);
}

- (void)openOverlay
{
    NSDictionary *event = @{
        @"id": [self identifier] != nil ? [self identifier] : @"",
        @"overlay": @YES
    };
    OGPluginUIEmitCanvasEvent(event);
}

- (void)blockOwner
{
    if (self->_ownerID < 1)
        return;
    NSDictionary *event = @{
        @"id": [self identifier] != nil ? [self identifier] : @"",
        @"blockUser": @(self->_ownerID),
        @"blocked": @(self->_ownerBlocked == 0)
    };
    OGPluginUIEmitCanvasEvent(event);
}

- (void)showOwner:(id)owner
{
    if (![owner isKindOfClass:[NSDictionary class]])
        return;
    id cells = [owner objectForKeyedSubscript:@"cells"];
    if ([cells isKindOfClass:[NSArray class]])
        [[self pad] setOwnedCells:cells];
    else
        [[self pad] setOwnedCells:nil];
    [[self pad] setNeedsDisplay];
    int uid = (int)[[owner objectForKeyedSubscript:@"uid"] integerValue];
    [self setOwnerID:uid];
    [[self ownerPanel] setHidden:uid < 1];
    if (uid < 1)
        return;
    [self setOwnerBlocked:[[owner objectForKeyedSubscript:@"blocked"] boolValue]];
    id name = [owner objectForKeyedSubscript:@"name"];
    if (![name isKindOfClass:[NSString class]])
        name = @"";
    id when = [owner objectForKeyedSubscript:@"when"];
    if (![when isKindOfClass:[NSString class]])
        when = @"";
    [[self ownerLabel] setText:[NSString stringWithFormat:@"%@ (%ld)\n%@", name, (long)uid, when]];
    [[self ownerBlock] setHidden:![[owner objectForKeyedSubscript:@"canBlock"] boolValue]];
    id blockLabel = [owner objectForKeyedSubscript:@"blockLabel"];
    if (![blockLabel isKindOfClass:[NSString class]])
        blockLabel = @"Block";
    id unblockLabel = [owner objectForKeyedSubscript:@"unblockLabel"];
    if (![unblockLabel isKindOfClass:[NSString class]])
        unblockLabel = @"Unblock";
    [[self ownerBlock] setTitle:[self ownerBlocked] ? unblockLabel : blockLabel forState:UIControlStateNormal];
}

- (void)updateStatus:(id)status
{
    if ([status isKindOfClass:[NSString class]])
        [[self statusLabel] setText:status];
}

- (void)replaceSavedPalette:(NSArray *)colors
{
    if (![colors isKindOfClass:[NSArray class]] || [colors count] != 15)
        return;
    [self setSavedColors:[colors mutableCopy]];
    [self refreshSwatches];
}

- (void)selectTool:(id)sender
{
    NSInteger tag = [sender tag];
    NSUInteger labelCount = [[self labels] count];
    if (tag == 4)
    {
        [[self pad] undo];
        return;
    }
    if (tag == 5 && labelCount >= 7)
    {
        [[self pad] redo];
        return;
    }
    NSInteger sendIndex = labelCount > 6 ? 6 : 5;
    if (tag == sendIndex)
    {
        NSDictionary *event = @{
            @"id": [self identifier] != nil ? [self identifier] : @"",
            @"send": @YES
        };
        OGPluginUIEmitCanvasEvent(event);
        return;
    }
    [[self pad] setTool:(int)tag];
}

- (void)dismissCanvas
{
    NSDictionary *event = @{
        @"id": [self identifier] != nil ? [self identifier] : @"",
        @"closed": @YES
    };
    OGPluginUIEmitCanvasEvent(event);
    if ([self respondsToSelector:@selector(dismissViewControllerAnimated:completion:)])
        [self dismissViewControllerAnimated:YES completion:nil];
    else
        [self dismissModalViewControllerAnimated:YES];
}

- (void)replacePixels:(NSData *)data
{
    [[self pad] loadPixels:data];
}

- (void)replaceViewport:(NSDictionary *)viewport
{
    unsigned int side = [[viewport objectForKeyedSubscript:@"side"] unsignedIntegerValue];
    id pixels = [viewport objectForKeyedSubscript:@"pixels"];
    if (side < 4 || side > 384)
        return;
    if (![pixels isKindOfClass:[NSData class]])
        return;
    if ([pixels length] != (NSUInteger)(4 * side * side))
        return;
    [[self pad] setOriginX:(int)[[viewport objectForKeyedSubscript:@"originX"] integerValue]];
    [[self pad] setOriginY:(int)[[viewport objectForKeyedSubscript:@"originY"] integerValue]];
    [[self pad] setZoom:1.0f];
    [[self pad] setOffset:CGPointZero];
    [[self pad] setSide:side];
    [[self pad] loadPixels:pixels];
}

- (void)replaceGuide:(NSDictionary *)guide
{
    unsigned int generation = [self guideGeneration] + 1;
    [self setGuideGeneration:generation];
    NSData *data = [guide objectForKeyedSubscript:@"guide"];
    if (![data isKindOfClass:[NSData class]] || [data length] == 0 || [data length] > 0x6000000)
    {
        [self setGuideSource:nil];
        [self setGuideCache:nil];
        [[self pad] setGuide:nil];
        [[self pad] setGuidePixels:nil];
        [[self pad] setGuideWidth:0];
        [[self pad] setGuideHeight:0];
        [self setGuidePalette:nil];
        [[self pad] setGuideAlpha:0.0f];
        [self refreshGuidePalette];
        [[self pad] setNeedsDisplay];
        return;
    }
    unsigned int side = (unsigned int)[[guide objectForKeyedSubscript:@"guideSide"] unsignedIntegerValue];
    unsigned int colors = (unsigned int)[[guide objectForKeyedSubscript:@"guideColors"] unsignedIntegerValue];
    int x = (int)[[guide objectForKeyedSubscript:@"guideX"] integerValue];
    int y = (int)[[guide objectForKeyedSubscript:@"guideY"] integerValue];
    float alpha = (float)[[guide objectForKeyedSubscript:@"guideAlpha"] doubleValue];
    if (alpha > 1.0f)
        alpha = 1.0f;
    if (alpha <= 0.0f)
        alpha = 0.0f;
    if (side > 384)
        side = 384;
    if (side <= 4)
        side = 4;
    if (colors > 64)
        colors = 64;
    if (colors <= 2)
        colors = 2;
    BOOL cached = side == [self guideCachedSide] && colors == [self guideCachedColors] && [[self guideSource] isEqualToData:data] && [self guideCache] != nil;
    if (cached)
    {
        [[self pad] setGuideX:x];
        [[self pad] setGuideY:y];
        [self setGuideOpacity:alpha];
        [[self pad] setGuideAlpha:[self guideExpanded] ? alpha : 0.0f];
        [self refreshGuidePalette];
        [[self pad] setNeedsDisplay];
        return;
    }
    [self setGuideSource:data];
    [self setGuideCachedSide:side];
    [self setGuideCachedColors:colors];
    [self setGuideCache:nil];
    [[self pad] setGuide:nil];
    [[self pad] setGuideAlpha:0.0f];
    [[self pad] setGuidePixels:nil];
    [[self pad] setGuideWidth:0];
    [[self pad] setGuideHeight:0];
    [self setGuidePalette:nil];
    [self refreshGuidePalette];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        NSDictionary *info = OGCanvasPreviewImageInfo(data, side, colors);
        dispatch_async(dispatch_get_main_queue(), ^
        {
            if ([self guideGeneration] != generation || info == nil)
                return;
            [[self pad] setGuide:[info objectForKeyedSubscript:@"image"]];
            [[self pad] setGuidePixels:[info objectForKeyedSubscript:@"pixels"]];
            [[self pad] setGuideWidth:[[info objectForKeyedSubscript:@"width"] unsignedIntValue]];
            [[self pad] setGuideHeight:[[info objectForKeyedSubscript:@"height"] unsignedIntValue]];
            [self setGuidePalette:[info objectForKeyedSubscript:@"palette"]];
            [[self pad] setGuideX:x];
            [[self pad] setGuideY:y];
            [self setGuideCache:info];
            [self setGuideOpacity:alpha];
            [[self pad] setGuideAlpha:[self guideExpanded] ? alpha : 0.0f];
            [self refreshGuidePalette];
            [[self pad] setNeedsDisplay];
        });
    });
    [[self pad] setNeedsDisplay];
}

@end

#endif
