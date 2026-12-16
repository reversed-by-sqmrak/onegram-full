#import "OGPluginSDKCanvas.h"

#if OG_PLUGINS_AVAILABLE

#import <ImageIO/ImageIO.h>

#import "OGCanvasTemplateController.h"
#import "OGPluginCanvasController.h"

static UIViewController *OGSDKCanvasTopController(void)
{
    UIWindow *window = [[UIApplication sharedApplication] keyWindow];
    UIViewController *controller = [window rootViewController];
    if (controller == nil)
        return nil;
    while ([controller presentedViewController] != nil)
        controller = [controller presentedViewController];
    return controller;
}

static void OGSDKCanvasPresent(UIViewController *presenter, UIViewController *controller)
{
    if ([presenter respondsToSelector:@selector(presentViewController:animated:completion:)])
        [presenter presentViewController:controller animated:YES completion:nil];
    else
        [presenter presentModalViewController:controller animated:YES];
}

@implementation OGPluginSDKCanvas

+ (id)presentTemplateWithDescription:(id)description
{
    if (![NSThread isMainThread])
        return nil;
    if (![description isKindOfClass:[NSDictionary class]])
        return nil;
    id image = [description objectForKeyedSubscript:@"image"];
    if (![image isKindOfClass:[NSData class]] || [image length] == 0 || [image length] > 0x6000000)
        return nil;
    UIViewController *presenter = OGSDKCanvasTopController();
    if (presenter == nil)
        return nil;
    OGCanvasTemplateController *controller = [[OGCanvasTemplateController alloc] init];
    [controller setIdentifier:[description objectForKeyedSubscript:@"id"]];
    [controller setImageData:image];
    [controller setTemplateName:[description objectForKeyedSubscript:@"name"]];
    [controller setDetails:[description objectForKeyedSubscript:@"details"]];
    [controller setActions:[description objectForKeyedSubscript:@"actions"]];
    unsigned int side = (unsigned int)[[description objectForKeyedSubscript:@"side"] unsignedIntegerValue];
    if (side > 384)
        side = 384;
    if (side <= 4)
        side = 4;
    [controller setSide:side];
    unsigned int colors = (unsigned int)[[description objectForKeyedSubscript:@"colors"] unsignedIntegerValue];
    if (colors > 64)
        colors = 64;
    if (colors <= 2)
        colors = 2;
    [controller setColors:colors];
    OGSDKCanvasPresent(presenter, controller);
    return controller;
}

+ (id)jpegFromImageData:(id)data
{
    if (![NSThread isMainThread])
        return nil;
    if (![data isKindOfClass:[NSData class]] || [data length] == 0 || [data length] > 0x6000000)
        return nil;
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (source == NULL)
        return nil;
    NSDictionary *options = @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize: @384
    };
    CGImageRef thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (thumbnail == NULL)
        return nil;
    UIImage *image = [UIImage imageWithCGImage:thumbnail];
    CGImageRelease(thumbnail);
    return UIImageJPEGRepresentation(image, 0.88f);
}

+ (id)presentWithDescription:(id)description
{
    if (![NSThread isMainThread])
        return nil;
    if (![description isKindOfClass:[NSDictionary class]])
        return nil;
    NSInteger sideValue = [[description objectForKeyedSubscript:@"side"] integerValue];
    if (sideValue < 4 || sideValue > 384)
        return nil;
    unsigned int side = (unsigned int)sideValue;
    id pixels = [description objectForKeyedSubscript:@"pixels"];
    if (![pixels isKindOfClass:[NSData class]] || [pixels length] != (NSUInteger)(4 * side * side))
        return nil;
    UIViewController *presenter = OGSDKCanvasTopController();
    if (presenter == nil)
        return nil;
    OGPluginCanvasController *controller = [[OGPluginCanvasController alloc] init];
    [controller setIdentifier:[description objectForKeyedSubscript:@"id"]];
    [controller setLabels:[description objectForKeyedSubscript:@"tools"]];
    [controller setGuideExpanded:1];
    NSMutableArray *savedColors = [NSMutableArray arrayWithCapacity:15];
    id savedPalette = [description objectForKeyedSubscript:@"savedPalette"];
    for (unsigned int index = 0; index < 15; index++)
    {
        id color = nil;
        if ([savedPalette isKindOfClass:[NSArray class]] && index < [savedPalette count])
        {
            color = [savedPalette objectAtIndexedSubscript:index];
            if (![color isKindOfClass:[NSNumber class]])
                color = nil;
        }
        [savedColors addObject:color != nil ? color : @0];
    }
    [controller setSavedColors:savedColors];
    [controller view];
    OGPluginCanvasPad *pad = [controller pad];
    [pad setSide:side];
    [pad setPalette:[description objectForKeyedSubscript:@"palette"]];
    [pad setColor:(int)[[description objectForKeyedSubscript:@"color"] integerValue]];
    [pad setOriginX:(int)[[description objectForKeyedSubscript:@"originX"] integerValue]];
    [pad setOriginY:(int)[[description objectForKeyedSubscript:@"originY"] integerValue]];
    [pad loadPixels:pixels];
    [controller replaceGuide:description];
    id labels = [description objectForKeyedSubscript:@"labels"];
    if ([labels isKindOfClass:[NSDictionary class]])
    {
        [controller setTexts:labels];
        id shop = [labels objectForKeyedSubscript:@"shop"];
        if ([shop isKindOfClass:[NSString class]])
            [[controller shopButton] setTitle:shop forState:UIControlStateNormal];
        id overlay = [labels objectForKeyedSubscript:@"overlay"];
        if ([overlay isKindOfClass:[NSString class]])
            [[controller overlayButton] setTitle:overlay forState:UIControlStateNormal];
    }
    [controller refreshSwatches];
    OGSDKCanvasPresent(presenter, controller);
    return controller;
}

@end

#endif
