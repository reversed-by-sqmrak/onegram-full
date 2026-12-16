#import "OGPlatformQRCodeDetector.h"

#if OG_PLUGINS_AVAILABLE

#import "OGPlatformQRCodeDetection.h"
#import "../thirdparty/quirc/quirc.h"
#include <string.h>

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
        return @[];

    uint8_t *buffer = [self beginWithWidth:width height:height];
    if (buffer == NULL)
        return @[];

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
