#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <ImageIO/ImageIO.h>
#import <UIKit/UIKit.h>

@interface OGSceneAnimatedSource : NSObject
{
    NSData *_sourceData;
    NSArray *_frames;
    NSData *_commonChunks;
    NSData *_imageHeader;
    CGImageSourceRef _gifSource;
    CGContextRef _context;
    NSMutableData *_canvas;
    NSMutableData *_output;
    unsigned int _width;
    unsigned int _height;
    unsigned int _sourceWidth;
    unsigned int _sourceHeight;
    int _renderedIndex;
    double _duration;
    unsigned int _background;
    char _isWebP;
    char _isAPNG;
}

+ (char)supportsFormat:(NSString *)format;
- (instancetype)initWithData:(NSData *)data width:(unsigned long)width height:(unsigned long)height format:(NSString *)format;
- (char)prepareWebP;
- (char)prepareAPNG;
- (char)prepareGIF;
- (CGImageRef)copyFrameImage:(NSDictionary *)frame CF_RETURNS_RETAINED;
- (double)duration;
- (bool)hasAlpha;
- (unsigned int)memoryCost;
- (bool)renderAtTime:(double)time intoBGRA:(char *)bgra cancelled:(bool (^)(void))cancelled;

@end

#endif
