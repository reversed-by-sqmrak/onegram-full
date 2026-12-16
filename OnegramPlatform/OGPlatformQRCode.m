#import "OGPlatformQRCode.h"
#import "../OnegramPlugins/OGPlatformQRCodeDetector.h"
#import "../OnegramPlugins/OGPlatformQRCodeDetection.h"
#import "../OnegramPlugins/OGPlatformQRCodeMatrix.h"
#import "OGPlatformQRCodeGenerator.h"
#include "../thirdparty/quirc/quirc.h"
#include <math.h>
#include <string.h>

#if !OG_PLUGINS_AVAILABLE

@interface OGPlatformQRCodeMatrix : NSObject

@property (nonatomic, readonly) int size;

- (instancetype)initWithSize:(int)size modules:(NSData *)modules;
- (bool)isDarkAtX:(int)x y:(int)y;

@end

@implementation OGPlatformQRCodeMatrix
{
    NSData *_modules;
}

- (instancetype)initWithSize:(int)size modules:(NSData *)modules
{
    self = [super init];
    if (self != nil)
    {
        _size = size;
        _modules = modules;
    }
    return self;
}

- (bool)isDarkAtX:(int)x y:(int)y
{
    if (x < 0 || y < 0 || x >= _size || y >= _size)
        return false;
    const uint8_t *bytes = _modules.bytes;
    if (bytes == NULL)
        return false;
    return bytes[y * _size + x] != 0;
}

@end

#endif

#if !OG_PLUGINS_AVAILABLE

// armv6 cannot link the plugin bundle, so keep the same detector surface here
@interface OGPlatformQRCodeDetection : NSObject

@property (nonatomic, readonly) NSString *payload;
@property (nonatomic, readonly) CGPoint topLeft;
@property (nonatomic, readonly) CGPoint topRight;
@property (nonatomic, readonly) CGPoint bottomRight;
@property (nonatomic, readonly) CGPoint bottomLeft;

- (instancetype)initWithPayload:(NSString *)payload corners:(const struct quirc_point *)corners;

@end

@interface OGPlatformQRCodeDetector : NSObject

- (void)dealloc;
- (uint8_t *)beginWithWidth:(int)width height:(int)height;
- (NSArray *)decodeCurrentBuffer;
- (NSArray *)detectInGrayscalePixels:(const uint8_t *)pixels width:(int)width height:(int)height bytesPerRow:(size_t)bytesPerRow;

@end

@implementation OGPlatformQRCodeDetection

- (instancetype)initWithPayload:(NSString *)payload corners:(const struct quirc_point *)corners
{
    self = [super init];
    if (self != nil)
    {
        _payload = payload;
        _topLeft = CGPointMake((CGFloat)corners[0].x, (CGFloat)corners[0].y);
        _topRight = CGPointMake((CGFloat)corners[1].x, (CGFloat)corners[1].y);
        _bottomRight = CGPointMake((CGFloat)corners[2].x, (CGFloat)corners[2].y);
        _bottomLeft = CGPointMake((CGFloat)corners[3].x, (CGFloat)corners[3].y);
    }
    return self;
}

@end

@implementation OGPlatformQRCodeDetector
{
    struct quirc *_decoder;
    int _width;
    int _height;
}

- (void)dealloc
{
    if (_decoder != NULL)
        quirc_destroy(_decoder);
}

- (uint8_t *)beginWithWidth:(int)width height:(int)height
{
    if (_decoder == NULL)
    {
        _decoder = quirc_new();
        if (_decoder == NULL)
            return NULL;
    }

    if (_width != width || _height != height)
    {
        if (quirc_resize(_decoder, width, height) < 0)
        {
            _width = 0;
            _height = 0;
            return NULL;
        }
        _width = width;
        _height = height;
    }

    return quirc_begin(_decoder, NULL, NULL);
}

- (NSArray *)decodeCurrentBuffer
{
    quirc_end(_decoder);
    NSMutableArray *results = [[NSMutableArray alloc] init];
    int count = quirc_count(_decoder);
    for (int i = 0; i < count; i++)
    {
        struct quirc_code code;
        quirc_extract(_decoder, i, &code);
        struct quirc_data data;
        quirc_decode_error_t error = quirc_decode(&code, &data);
        if (error == QUIRC_ERROR_DATA_ECC)
        {
            quirc_flip(&code);
            error = quirc_decode(&code, &data);
        }
        if (error == QUIRC_SUCCESS && data.payload_len >= 1)
        {
            NSString *payload = [[NSString alloc] initWithBytes:data.payload length:(NSUInteger)data.payload_len encoding:NSUTF8StringEncoding];
            if (payload == nil)
                payload = [[NSString alloc] initWithBytes:data.payload length:(NSUInteger)data.payload_len encoding:NSASCIIStringEncoding];
            if (payload.length != 0)
            {
                OGPlatformQRCodeDetection *detection = [[OGPlatformQRCodeDetection alloc] initWithPayload:payload corners:code.corners];
                [results addObject:detection];
            }
        }
    }
    return results;
}

- (NSArray *)detectInGrayscalePixels:(const uint8_t *)pixels width:(int)width height:(int)height bytesPerRow:(size_t)bytesPerRow
{
    if (pixels == NULL || width < 1 || height < 1)
        return [NSArray array];

    uint8_t *buffer = [self beginWithWidth:width height:height];
    if (buffer == NULL)
        return [NSArray array];

    for (int y = 0; y < height; y++)
        memcpy(buffer + y * width, pixels + y * bytesPerRow, (size_t)width);

    NSArray *results = [self decodeCurrentBuffer];
    if (results.count != 0)
        return results;

    buffer = quirc_begin(_decoder, NULL, NULL);
    for (int y = 0; y < height; y++)
    {
        for (int x = 0; x < width; x++)
            buffer[y * width + x] = (uint8_t)(~pixels[y * bytesPerRow + x]);
    }
    return [self decodeCurrentBuffer];
}

@end

#endif


NSString *OGPlatformReadQRCode(UIImage *image)
{
    CGImageRef source = image.CGImage;
    if (source == NULL)
        return nil;
    size_t sourceWidth = CGImageGetWidth(source);
    size_t sourceHeight = CGImageGetHeight(source);
    if (sourceWidth == 0 || sourceHeight == 0)
        return nil;
    double scale = MIN(1.0, 1280.0 / MAX(sourceWidth, sourceHeight));
    int width = MAX(1, (int)floor(sourceWidth * scale));
    int height = MAX(1, (int)floor(sourceHeight * scale));
    struct quirc *decoder = quirc_new();
    if (decoder == NULL)
        return nil;
    if (quirc_resize(decoder, width, height) < 0)
    {
        quirc_destroy(decoder);
        return nil;
    }
    uint8_t *pixels = quirc_begin(decoder, NULL, NULL);
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceGray();
    CGContextRef context = CGBitmapContextCreate(pixels, width, height, 8, width, colorSpace, kCGImageAlphaNone);
    CGColorSpaceRelease(colorSpace);
    if (context == NULL)
    {
        quirc_destroy(decoder);
        return nil;
    }
    CGContextSetGrayFillColor(context, 1.0, 1.0);
    CGContextFillRect(context, CGRectMake(0, 0, width, height));
    CGContextDrawImage(context, CGRectMake(0, 0, width, height), source);
    CGContextRelease(context);
    quirc_end(decoder);
    NSString *result = nil;
    for (int index = 0; index < quirc_count(decoder); index++)
    {
        struct quirc_code code;
        struct quirc_data data;
        quirc_extract(decoder, index, &code);
        quirc_decode_error_t error = quirc_decode(&code, &data);
        if (error == QUIRC_ERROR_DATA_ECC)
        {
            quirc_flip(&code);
            error = quirc_decode(&code, &data);
        }
        if (error == QUIRC_SUCCESS)
        {
            NSString *value = [[NSString alloc] initWithBytes:data.payload length:data.payload_len encoding:NSUTF8StringEncoding];
            if ([value hasPrefix:@"tg://login?token="])
            {
                result = value;
                break;
            }
        }
    }
    quirc_destroy(decoder);
    return result;
}

NSArray *OGPlatformDetectQRCodes(UIImage *image)
{
    CGImageRef source = image.CGImage;
    if (source == NULL)
        return [NSArray array];
    size_t sourceWidth = CGImageGetWidth(source);
    size_t sourceHeight = CGImageGetHeight(source);
    if (sourceWidth == 0 || sourceHeight == 0)
        return [NSArray array];

    double scale = MIN(1.0, 1280.0 / MAX(sourceWidth, sourceHeight));
    int width = MAX(1, (int)floor(sourceWidth * scale));
    int height = MAX(1, (int)floor(sourceHeight * scale));
    NSMutableData *data = [[NSMutableData alloc] initWithLength:(NSUInteger)height * (NSUInteger)width];
    if (data == nil)
        return [NSArray array];

    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceGray();
    CGContextRef context = CGBitmapContextCreate(data.mutableBytes, (size_t)width, (size_t)height,
                                                 8, (size_t)width, colorSpace, 0);
    CGColorSpaceRelease(colorSpace);
    if (context == NULL)
        return [NSArray array];

    CGContextSetGrayFillColor(context, 1.0, 1.0);
    CGContextFillRect(context, CGRectMake(0, 0, width, height));
    CGContextDrawImage(context, CGRectMake(0, 0, width, height), source);
    CGContextRelease(context);

    OGPlatformQRCodeDetector *detector = [[OGPlatformQRCodeDetector alloc] init];
    NSArray *results = [detector detectInGrayscalePixels:data.bytes width:width height:height
                                              bytesPerRow:(size_t)width];
    return results != nil ? results : [NSArray array];
}

OGPlatformQRCodeMatrix *OGPlatformQRCodeEncode(NSString *text, int errorCorrectionLevel)
{
    const char *utf8 = text != nil ? [text UTF8String] : NULL;
    if (utf8 == NULL)
        return nil;
    uint8_t *tempBuffer = malloc(qrcodegen_BUFFER_LEN_MAX);
    uint8_t *qrcode = malloc(qrcodegen_BUFFER_LEN_MAX);
    if (tempBuffer == NULL || qrcode == NULL)
    {
        free(tempBuffer);
        free(qrcode);
        return nil;
    }
    enum qrcodegen_Ecc level = qrcodegen_Ecc_MEDIUM;
    if ((unsigned int)errorCorrectionLevel <= (unsigned int)qrcodegen_Ecc_HIGH)
        level = (enum qrcodegen_Ecc)errorCorrectionLevel;
    OGPlatformQRCodeMatrix *matrix = nil;
    if (qrcodegen_encodeText(utf8, tempBuffer, qrcode, level, 1, qrcodegen_VERSION_MAX, qrcodegen_Mask_AUTO, false))
    {
        int size = qrcodegen_getSize(qrcode);
        NSMutableData *modules = [[NSMutableData alloc] initWithLength:(NSUInteger)size * (NSUInteger)size];
        if (modules != nil)
        {
            uint8_t *bytes = modules.mutableBytes;
            for (int row = 0; row < size; row++)
            {
                for (int column = 0; column < size; column++)
                    bytes[row * size + column] = qrcodegen_getModule(qrcode, column, row) ? 1 : 0;
            }
            matrix = [[OGPlatformQRCodeMatrix alloc] initWithSize:size modules:modules];
        }
    }
    free(tempBuffer);
    free(qrcode);
    return matrix;
}
