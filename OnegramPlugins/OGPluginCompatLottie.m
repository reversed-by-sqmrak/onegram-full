#import "OGPluginCompatLottie.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>
#import <ImageIO/ImageIO.h>
#import "../Telegraph/TGAnimatedStickerFrames.h"

@implementation OGPluginCompatLottie

+ (NSString *)validatedPath:(NSString *)path width:(int)width height:(int)height
{
    if (![path isKindOfClass:[NSString class]] || !path.isAbsolutePath)
        return nil;
    if (width < 1 || height < 1 || width > 1024 || height > 1024)
        return nil;
    NSString *resolved = [[path stringByStandardizingPath] stringByResolvingSymlinksInPath];
    if (![resolved hasPrefix:[[NSHomeDirectory() stringByResolvingSymlinksInPath] stringByAppendingString:@"/"]])
        return nil;
    NSString *extension = [[resolved pathExtension] lowercaseString];
    if (![extension isEqualToString:@"tgs"] && ![extension isEqualToString:@"json"])
        return nil;
    NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:resolved error:NULL];
    if (attributes == nil || [attributes fileSize] > 0xC00000)
        return nil;
    return resolved;
}

+ (TGAnimatedStickerFrames *)framesForPath:(NSString *)path width:(int)width height:(int)height
{
    NSString *resolved = [self validatedPath:path width:width height:height];
    if (resolved == nil)
        return nil;
    NSString *key = [NSString stringWithFormat:@"%@:%ld:%ld", resolved, (long)width, (long)height];
    return [TGAnimatedStickerFrames framesWithKey:key filePath:resolved pixelSize:CGSizeMake(width, height)];
}

+ (NSDictionary *)infoForPath:(NSString *)path width:(int)width height:(int)height
{
    TGAnimatedStickerFrames *frames = [self framesForPath:path width:width height:height];
    if (frames == nil)
        return nil;
    CGImageRef poster = [frames copyPosterImage];
    if (poster == NULL)
        return nil;
    CGImageRelease(poster);
    NSUInteger frameCount = [frames frameCount];
    if (frameCount == 0)
        return nil;
    NSTimeInterval duration = [frames frameDuration];
    if (duration <= 0.0)
        return nil;
    return @{
        @"frames": @(frameCount),
        @"fps": @(1.0 / duration),
        @"width": @(width),
        @"height": @(height)
    };
}

+ (NSData *)frameForPath:(NSString *)path width:(int)width height:(int)height index:(int)index
{
    TGAnimatedStickerFrames *frames = [self framesForPath:path width:width height:height];
    if (frames == nil || index < 0 || [frames frameCount] <= (NSUInteger)index)
        return nil;
    CGImageRef image = [frames copyImageForFrame:(NSUInteger)index];
    if (image == NULL)
        return nil;
    NSMutableData *data = [NSMutableData dataWithLength:(NSUInteger)(4 * width * height)];
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(data.mutableBytes, (size_t)width, (size_t)height, 8, (size_t)(4 * width), colorSpace, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(colorSpace);
    if (context == NULL)
    {
        CGImageRelease(image);
        return nil;
    }
    CGContextDrawImage(context, CGRectMake(0.0f, 0.0f, width, height), image);
    CGContextRelease(context);
    CGImageRelease(image);
    return data;
}

@end

#endif
