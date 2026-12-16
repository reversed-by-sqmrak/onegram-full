#import "OGCanvasTemplateController.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>
#import <ImageIO/ImageIO.h>
#include <stdlib.h>

#import "OGCanvasPreview.h"
#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

NSDictionary *OGCanvasPreviewImageInfo(NSData *data, unsigned int side, unsigned int colors)
{
    if (![data isKindOfClass:[NSData class]] || [data length] == 0 || [data length] > 0x6000000)
        return nil;
    if (side < 4 || side > 384)
        return nil;
    if (colors < 2 || colors > 64)
        return nil;
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (source == NULL)
        return nil;
    NSDictionary *options = @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize: @384
    };
    CGImageRef thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (thumbnail == NULL)
        return nil;
    size_t width = CGImageGetWidth(thumbnail);
    size_t height = CGImageGetHeight(thumbnail);
    if (width == 0 || height == 0)
    {
        CGImageRelease(thumbnail);
        return nil;
    }
    size_t targetWidth;
    size_t targetHeight;
    if (width < height)
    {
        targetWidth = (2 * (size_t)side * width + height) / (2 * height);
        targetHeight = side;
    }
    else if (height < width)
    {
        targetWidth = side;
        targetHeight = (2 * (size_t)side * height + width) / (2 * width);
    }
    else
    {
        targetWidth = side;
        targetHeight = side;
    }
    if (targetWidth <= 1)
        targetWidth = 1;
    if (targetHeight <= 1)
        targetHeight = 1;
    size_t pixelCount = targetWidth * targetHeight;
    NSMutableData *bitmap = [NSMutableData dataWithLength:pixelCount * 4];
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate([bitmap mutableBytes], targetWidth, targetHeight, 8, targetWidth * 4, colorSpace, kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst);
    CGColorSpaceRelease(colorSpace);
    if (context == NULL)
    {
        CGImageRelease(thumbnail);
        return nil;
    }
    CGContextSetInterpolationQuality(context, kCGInterpolationNone);
    CGContextDrawImage(context, CGRectMake(0.0, 0.0, (CGFloat)targetWidth, (CGFloat)targetHeight), thumbnail);
    CGImageRelease(thumbnail);
    unsigned int *pixels = CGBitmapContextGetData(context);
    uint32_t *histogram = calloc(4096, sizeof(uint32_t));
    if (histogram == NULL)
    {
        CGContextRelease(context);
        return nil;
    }
    for (size_t index = 0; index < pixelCount; index++)
    {
        unsigned int pixel = pixels[index];
        if (pixel < 0x1000000)
            continue;
        unsigned int bucket = ((pixel >> 12) & 0xF00) | ((pixel >> 8) & 0xF0) | ((pixel >> 4) & 0xF);
        histogram[bucket]++;
    }
    NSUInteger bucketCount = 0;
    for (NSUInteger bucket = 0; bucket < 4096; bucket++)
    {
        if (histogram[bucket] != 0)
            bucketCount++;
    }
    typedef struct
    {
        uint32_t count;
        uint32_t bucket;
    } OGCanvasTemplateBucket;
    OGCanvasTemplateBucket *buckets = malloc(bucketCount * sizeof(OGCanvasTemplateBucket));
    if (buckets == NULL)
    {
        free(histogram);
        CGContextRelease(context);
        return nil;
    }
    NSUInteger position = 0;
    for (NSUInteger bucket = 0; bucket < 4096; bucket++)
    {
        if (histogram[bucket] == 0)
            continue;
        buckets[position].count = histogram[bucket];
        buckets[position].bucket = (uint32_t)bucket;
        position++;
    }
    free(histogram);
    for (NSUInteger i = 0; i < bucketCount; i++)
    {
        for (NSUInteger j = i + 1; j < bucketCount; j++)
        {
            if (buckets[j].count > buckets[i].count || (buckets[j].count == buckets[i].count && buckets[j].bucket < buckets[i].bucket))
            {
                OGCanvasTemplateBucket temporary = buckets[i];
                buckets[i] = buckets[j];
                buckets[j] = temporary;
            }
        }
    }
    unsigned int paletteCount = bucketCount < colors ? (unsigned int)bucketCount : colors;
    unsigned int paletteR[64];
    unsigned int paletteG[64];
    unsigned int paletteB[64];
    for (unsigned int index = 0; index < paletteCount; index++)
    {
        uint32_t bucket = buckets[index].bucket;
        paletteR[index] = ((bucket >> 8) & 0xF) * 17;
        paletteG[index] = ((bucket >> 4) & 0xF) * 17;
        paletteB[index] = (bucket & 0xF) * 17;
    }
    free(buckets);
    unsigned long long sumR[64] = {0};
    unsigned long long sumG[64] = {0};
    unsigned long long sumB[64] = {0};
    unsigned int counts[64] = {0};
    for (size_t index = 0; index < pixelCount; index++)
    {
        unsigned int pixel = pixels[index];
        if (pixel < 0x1000000)
            continue;
        unsigned int r = (pixel >> 16) & 0xFF;
        unsigned int g = (pixel >> 8) & 0xFF;
        unsigned int b = pixel & 0xFF;
        unsigned int best = 0;
        unsigned long long bestDistance = ~0ULL;
        for (unsigned int candidate = 0; candidate < paletteCount; candidate++)
        {
            long long dr = (long long)r - (long long)paletteR[candidate];
            long long dg = (long long)g - (long long)paletteG[candidate];
            long long db = (long long)b - (long long)paletteB[candidate];
            unsigned long long distance = (unsigned long long)(dr * dr + dg * dg + db * db);
            if (distance < bestDistance)
            {
                bestDistance = distance;
                best = candidate;
            }
        }
        sumR[best] += r;
        sumG[best] += g;
        sumB[best] += b;
        counts[best]++;
    }
    for (unsigned int index = 0; index < paletteCount; index++)
    {
        if (counts[index] == 0)
            continue;
        paletteR[index] = (unsigned int)(sumR[index] / counts[index]);
        paletteG[index] = (unsigned int)(sumG[index] / counts[index]);
        paletteB[index] = (unsigned int)(sumB[index] / counts[index]);
    }
    for (size_t index = 0; index < pixelCount; index++)
    {
        unsigned int pixel = pixels[index];
        if (pixel < 0x1000000)
            continue;
        unsigned int r = (pixel >> 16) & 0xFF;
        unsigned int g = (pixel >> 8) & 0xFF;
        unsigned int b = pixel & 0xFF;
        unsigned int best = 0;
        unsigned long long bestDistance = ~0ULL;
        for (unsigned int candidate = 0; candidate < paletteCount; candidate++)
        {
            long long dr = (long long)r - (long long)paletteR[candidate];
            long long dg = (long long)g - (long long)paletteG[candidate];
            long long db = (long long)b - (long long)paletteB[candidate];
            unsigned long long distance = (unsigned long long)(dr * dr + dg * dg + db * db);
            if (distance < bestDistance)
            {
                bestDistance = distance;
                best = candidate;
            }
        }
        pixels[index] = (pixel & 0xFF000000) | (paletteR[best] << 16) | (paletteG[best] << 8) | paletteB[best];
    }
    NSMutableArray *palette = [NSMutableArray array];
    for (unsigned int index = 0; index < paletteCount; index++)
        [palette addObject:@((uint32_t)(0xFF000000 | (paletteR[index] << 16) | (paletteG[index] << 8) | paletteB[index]))];
    NSData *pixelData = [NSData dataWithBytes:pixels length:pixelCount * 4];
    CGImageRef image = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    if (image == NULL)
        return nil;
    UIImage *result = [UIImage imageWithCGImage:image];
    CGImageRelease(image);
    return @{
        @"image": result,
        @"pixels": pixelData,
        @"width": @(targetWidth),
        @"height": @(targetHeight),
        @"palette": palette
    };
}

@implementation OGCanvasTemplateController

- (void)loadView
{
    UIView *view = [[UIView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [view setBackgroundColor:[UIColor colorWithWhite:0.09 alpha:1.0]];
    [self setView:view];
    UILabel *heading = [[UILabel alloc] initWithFrame:CGRectZero];
    [self setHeading:heading];
    [heading setText:[self templateName]];
    [heading setTextColor:[UIColor whiteColor]];
    [heading setFont:[UIFont boldSystemFontOfSize:20.0]];
    [heading setTextAlignment:UITextAlignmentCenter];
    [view addSubview:heading];
    UIImageView *preview = [[UIImageView alloc] initWithFrame:CGRectZero];
    [self setPreview:preview];
    [preview setContentMode:UIViewContentModeScaleAspectFit];
    [[preview layer] setMagnificationFilter:kCAFilterNearest];
    [preview setBackgroundColor:[UIColor colorWithWhite:0.15 alpha:1.0]];
    [[preview layer] setCornerRadius:8.0];
    [[preview layer] setMasksToBounds:YES];
    [view addSubview:preview];
    UILabel *summary = [[UILabel alloc] initWithFrame:CGRectZero];
    [self setSummary:summary];
    [summary setText:[self details]];
    [summary setNumberOfLines:0];
    [summary setTextColor:[UIColor colorWithWhite:0.76 alpha:1.0]];
    [summary setFont:[UIFont systemFontOfSize:13.0]];
    [summary setTextAlignment:UITextAlignmentCenter];
    [view addSubview:summary];
    UIView *buttons = [[UIView alloc] initWithFrame:CGRectZero];
    [self setButtons:buttons];
    [view addSubview:buttons];
    NSArray *actions = [self actions];
    for (NSUInteger index = 0; index < [actions count]; index++)
    {
        id action = [actions objectAtIndexedSubscript:index];
        if (![action isKindOfClass:[NSDictionary class]])
            continue;
        UIButton *button = [UIButton buttonWithType:UIButtonTypeRoundedRect];
        [button setTitle:[action objectForKeyedSubscript:@"title"] forState:UIControlStateNormal];
        [[button titleLabel] setFont:[UIFont boldSystemFontOfSize:15.0]];
        [button setTag:(NSInteger)index];
        [button addTarget:self action:@selector(performAction:) forControlEvents:UIControlEventTouchUpInside];
        [buttons addSubview:button];
    }
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGRect bounds = [self view].bounds;
    [[self heading] setFrame:CGRectMake(54.0, 15.0, bounds.size.width - 108.0, 42.0)];
    CGFloat top = bounds.size.height - 192.0;
    if (top < 150.0)
        top = 150.0;
    [[self preview] setFrame:CGRectMake(16.0, 60.0, MAX(bounds.size.width - 32.0, 1.0), top - 60.0)];
    [[self summary] setFrame:CGRectMake(14.0, top + 5.0, bounds.size.width - 28.0, 65.0)];
    [[self buttons] setFrame:CGRectMake(8.0, bounds.size.height - 118.0, bounds.size.width - 16.0, 112.0)];
    NSArray *subviews = [[self buttons] subviews];
    CGFloat step = 112.0 / (CGFloat)([subviews count] > 1 ? [subviews count] : 1);
    for (NSUInteger index = 0; index < [subviews count]; index++)
    {
        UIView *subview = [subviews objectAtIndexedSubscript:index];
        [subview setFrame:CGRectMake(0.0, step * (CGFloat)index, [[self buttons] bounds].size.width, step)];
    }
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    [close setFrame:CGRectMake(8.0, 17.0, 42.0, 36.0)];
    [close setTitle:@"×" forState:UIControlStateNormal];
    [close addTarget:self action:@selector(dismissCanvas) forControlEvents:UIControlEventTouchUpInside];
    [[self view] addSubview:close];
    NSData *imageData = [self imageData];
    unsigned int side = [self side];
    unsigned int colors = [self colors];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        NSDictionary *info = OGCanvasPreviewImageInfo(imageData, side, colors);
        UIImage *image = [info objectForKeyedSubscript:@"image"];
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [[self preview] setImage:image];
        });
    });
}

- (void)performAction:(id)sender
{
    NSInteger tag = [sender tag];
    if (tag < 0)
        return;
    NSArray *actions = [self actions];
    if (tag >= (NSInteger)[actions count])
        return;
    id action = [actions objectAtIndexedSubscript:(NSUInteger)tag];
    id name = [action objectForKeyedSubscript:@"name"];
    if (![name isKindOfClass:[NSString class]])
        return;
    NSDictionary *event = @{
        @"id": [self identifier] != nil ? [self identifier] : @"",
        @"templateAction": name
    };
    OGPluginUIEmitCanvasEvent(event);
    [self dismissCanvas];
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

@end

#endif
