#import "OGSceneAnimatedSource.h"

#if OG_PLUGINS_AVAILABLE

#import <ImageIO/ImageIO.h>
#include <math.h>
#include <string.h>
#include <zlib.h>

#import "../Telegraph/TGAnimatedStickerFrames.h"
#import "../thirdparty/WebP.framework/Headers/decode.h"
#import "../thirdparty/WebP.framework/Headers/demux.h"

static uint32_t OGSceneReadUInt32BE(const uint8_t *bytes)
{
    return ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) | ((uint32_t)bytes[2] << 8) | (uint32_t)bytes[3];
}

static uint16_t OGSceneReadUInt16BE(const uint8_t *bytes)
{
    return (uint16_t)(((uint16_t)bytes[0] << 8) | (uint16_t)bytes[1]);
}

static uint32_t OGSceneFourCC(char a, char b, char c, char d)
{
    return (uint32_t)(uint8_t)a | ((uint32_t)(uint8_t)b << 8) | ((uint32_t)(uint8_t)c << 16) | ((uint32_t)(uint8_t)d << 24);
}

static void OGSceneAppendChunk(NSMutableData *data, const char *type, const void *bytes, size_t length)
{
    uint8_t buffer[4];
    buffer[0] = (uint8_t)((length >> 24) & 0xFF);
    buffer[1] = (uint8_t)((length >> 16) & 0xFF);
    buffer[2] = (uint8_t)((length >> 8) & 0xFF);
    buffer[3] = (uint8_t)(length & 0xFF);
    [data appendBytes:buffer length:4];
    [data appendBytes:type length:4];
    if (length != 0)
        [data appendBytes:bytes length:length];
    uLong crc = crc32(0, (const Bytef *)type, 4);
    if (length != 0)
        crc = crc32(crc, (const Bytef *)bytes, (uInt)length);
    buffer[0] = (uint8_t)((crc >> 24) & 0xFF);
    buffer[1] = (uint8_t)((crc >> 16) & 0xFF);
    buffer[2] = (uint8_t)((crc >> 8) & 0xFF);
    buffer[3] = (uint8_t)(crc & 0xFF);
    [data appendBytes:buffer length:4];
}

static void OGSceneFillBackground(CGContextRef context, unsigned int background, CGRect rect)
{
    if ((background >> 24) == 0)
        return;
    CGFloat red = (CGFloat)((background >> 16) & 0xFF) / 255.0f;
    CGFloat green = (CGFloat)((background >> 8) & 0xFF) / 255.0f;
    CGFloat blue = (CGFloat)(background & 0xFF) / 255.0f;
    CGFloat alpha = (CGFloat)((background >> 24) & 0xFF) / 255.0f;
    CGContextSetRGBFillColor(context, red, green, blue, alpha);
    CGContextFillRect(context, rect);
}

@implementation OGSceneAnimatedSource

+ (char)supportsFormat:(NSString *)format
{
    return [@[ @"gif", @"webp", @"apng" ] containsObject:format];
}

- (instancetype)initWithData:(NSData *)data width:(unsigned long)width height:(unsigned long)height format:(NSString *)format
{
    self = [super init];
    if (self == nil)
        return nil;
    if (![data isKindOfClass:[NSData class]] || [data length] == 0 || [data length] > 0xC00000)
        return nil;
    if (width == 0 || height == 0 || width > 512 || height > 512)
        return nil;
    self->_sourceData = data;
    self->_width = width;
    self->_height = height;
    self->_renderedIndex = -1;
    self->_isWebP = [format isEqualToString:@"webp"];
    self->_isAPNG = [format isEqualToString:@"apng"];
    BOOL prepared;
    if (self->_isWebP)
        prepared = [self prepareWebP];
    else if (self->_isAPNG)
        prepared = [self prepareAPNG];
    else
        prepared = [self prepareGIF];
    if (!prepared || [self->_frames count] == 0 || [self->_frames count] > 600)
        return nil;
    if (self->_duration <= 0.0 || self->_duration > 60.0)
        return nil;
    self->_canvas = [NSMutableData dataWithLength:(NSUInteger)4 * self->_height * self->_width];
    self->_output = [NSMutableData dataWithLength:(NSUInteger)4 * self->_height * self->_width];
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    self->_context = CGBitmapContextCreate([self->_canvas mutableBytes], self->_width, self->_height, 8, 4 * self->_width, colorSpace, 0x2002);
    CGColorSpaceRelease(colorSpace);
    if (self->_context == NULL)
        return nil;
    if (self->_isWebP)
        OGSceneFillBackground(self->_context, self->_background, CGRectMake(0.0, 0.0, self->_width, self->_height));
    return self;
}

- (void)dealloc
{
    if (self->_context != NULL)
        CGContextRelease(self->_context);
    if (self->_gifSource != NULL)
        CFRelease(self->_gifSource);
}

- (char)prepareWebP
{
    WebPData webpData;
    webpData.bytes = [self->_sourceData bytes];
    webpData.size = [self->_sourceData length];
    WebPDemuxer *demuxer = WebPDemuxInternal(&webpData, 0, NULL, WEBP_DEMUX_ABI_VERSION);
    if (demuxer == NULL)
        return false;
    self->_sourceWidth = WebPDemuxGetI(demuxer, WEBP_FF_CANVAS_WIDTH);
    self->_sourceHeight = WebPDemuxGetI(demuxer, WEBP_FF_CANVAS_HEIGHT);
    self->_background = WebPDemuxGetI(demuxer, WEBP_FF_BACKGROUND_COLOR);
    unsigned int frameCount = WebPDemuxGetI(demuxer, WEBP_FF_FRAME_COUNT);
    bool valid = self->_sourceWidth != 0 && self->_sourceHeight != 0 && self->_sourceWidth <= 0x2000 && self->_sourceHeight <= 0x2000 && frameCount != 0 && frameCount <= 600;
    if (!valid)
    {
        WebPDemuxDelete(demuxer);
        return false;
    }
    NSMutableArray *frames = [NSMutableArray arrayWithCapacity:frameCount];
    WebPIterator iterator;
    for (unsigned int index = 1; index <= frameCount; index++)
    {
        if (WebPDemuxGetFrame(demuxer, (int)index, &iterator) == 0)
            break;
        BOOL frameValid = iterator.complete != 0 && iterator.fragment.size != 0 && iterator.width >= 1 && iterator.height >= 1 && iterator.x_offset >= 0 && iterator.y_offset >= 0 && (unsigned int)iterator.width <= self->_sourceWidth && (unsigned int)iterator.height <= self->_sourceHeight && (unsigned int)iterator.x_offset <= self->_sourceWidth - (unsigned int)iterator.width && (unsigned int)iterator.y_offset <= self->_sourceHeight - (unsigned int)iterator.height;
        if (frameValid)
        {
            double delay = (double)iterator.duration / 1000.0;
            if (delay <= 0.02)
                delay = 0.02;
            self->_duration += delay;
            NSData *bytes = [NSData dataWithBytes:iterator.fragment.bytes length:iterator.fragment.size];
            NSDictionary *frame = @{
                @"bytes": bytes,
                @"x": @(iterator.x_offset),
                @"y": @(iterator.y_offset),
                @"width": @(iterator.width),
                @"height": @(iterator.height),
                @"delay": @(delay),
                @"blend": @(iterator.blend_method == WEBP_MUX_BLEND ? 1 : 0),
                @"dispose": @(iterator.dispose_method)
            };
            [frames addObject:frame];
        }
        WebPDemuxReleaseIterator(&iterator);
        if (!frameValid)
        {
            WebPDemuxDelete(demuxer);
            return false;
        }
    }
    WebPDemuxDelete(demuxer);
    self->_frames = frames;
    return [frames count] == frameCount;
}

- (char)prepareAPNG
{
    NSData *source = self->_sourceData;
    if ([source length] < 45)
        return false;
    const uint8_t *bytes = [source bytes];
    static const uint8_t signature[8] = { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A };
    if (memcmp(bytes, signature, 8) != 0)
        return false;
    NSMutableData *commonChunks = [NSMutableData data];
    NSMutableArray *frames = [NSMutableArray array];
    uint32_t expectedFrames = 0;
    uint32_t sequence = 0;
    bool animationSeen = false;
    bool seenIDAT = false;
    NSMutableData *frameData = nil;
    NSMutableDictionary *frame = nil;
    size_t offset = 8;
    while (offset + 12 <= [source length])
    {
        uint32_t length = OGSceneReadUInt32BE(bytes + offset);
        if (length > [source length] - offset - 12)
            return false;
        const uint8_t *typeBytes = bytes + offset + 4;
        uint32_t type = OGSceneFourCC((char)typeBytes[0], (char)typeBytes[1], (char)typeBytes[2], (char)typeBytes[3]);
        const uint8_t *chunkData = bytes + offset + 8;
        uint32_t storedCRC = OGSceneReadUInt32BE(bytes + offset + 8 + length);
        uLong crc = crc32(0, (const Bytef *)typeBytes, 4);
        crc = crc32(crc, chunkData, (uInt)length);
        if ((uint32_t)crc != storedCRC)
            return false;
        if (type == OGSceneFourCC('I', 'H', 'D', 'R'))
        {
            if (offset != 8 || length != 13)
                return false;
            self->_sourceWidth = OGSceneReadUInt32BE(chunkData);
            self->_sourceHeight = OGSceneReadUInt32BE(chunkData + 4);
            if (self->_sourceWidth == 0 || self->_sourceHeight == 0 || self->_sourceWidth > 0x2000 || self->_sourceHeight > 0x2000)
                return false;
            self->_imageHeader = [NSData dataWithBytes:chunkData length:13];
        }
        else if (type == OGSceneFourCC('a', 'c', 'T', 'L'))
        {
            if (length != 8 || seenIDAT || animationSeen)
                return false;
            expectedFrames = OGSceneReadUInt32BE(chunkData);
            if (expectedFrames == 0 || expectedFrames > 600)
                return false;
            animationSeen = true;
        }
        else if (type == OGSceneFourCC('f', 'c', 'T', 'L'))
        {
            if (!animationSeen || length != 26 || OGSceneReadUInt32BE(chunkData) != sequence)
                return false;
            uint32_t frameWidth = OGSceneReadUInt32BE(chunkData + 4);
            uint32_t frameHeight = OGSceneReadUInt32BE(chunkData + 8);
            uint32_t frameX = OGSceneReadUInt32BE(chunkData + 12);
            uint32_t frameY = OGSceneReadUInt32BE(chunkData + 16);
            uint32_t delayNum = OGSceneReadUInt16BE(chunkData + 20);
            uint32_t delayDen = OGSceneReadUInt16BE(chunkData + 22);
            uint8_t dispose = chunkData[24];
            uint8_t blend = chunkData[25];
            if (frameWidth == 0 || frameHeight == 0 || frameWidth > self->_sourceWidth || frameHeight > self->_sourceHeight || frameX > self->_sourceWidth - frameWidth || frameY > self->_sourceHeight - frameHeight || dispose > 2 || blend > 1)
                return false;
            if (frame != nil && [frameData length] != 0)
            {
                [frame setObject:[frameData copy] forKeyedSubscript:@"bytes"];
                [frames addObject:frame];
            }
            sequence++;
            double seconds = delayDen != 0 ? (double)delayNum / (double)delayDen : (double)delayNum / 100.0;
            if (seconds <= 0.02)
                seconds = 0.02;
            self->_duration += seconds;
            frame = [@{
                @"x": @(frameX),
                @"y": @(frameY),
                @"width": @(frameWidth),
                @"height": @(frameHeight),
                @"delay": @(seconds),
                @"dispose": @(dispose),
                @"blend": @(blend == 1 ? 1 : 0)
            } mutableCopy];
            frameData = [NSMutableData data];
        }
        else if (type == OGSceneFourCC('I', 'D', 'A', 'T'))
        {
            if (frame != nil)
                [frameData appendBytes:chunkData length:length];
            seenIDAT = true;
        }
        else if (type == OGSceneFourCC('f', 'd', 'A', 'T'))
        {
            if (frame == nil || length < 4 || OGSceneReadUInt32BE(chunkData) != sequence)
                return false;
            [frameData appendBytes:chunkData + 4 length:length - 4];
            sequence++;
        }
        else if (type == OGSceneFourCC('I', 'E', 'N', 'D'))
        {
            bool atEnd = offset + length + 12 == [source length];
            if (length != 0 || !animationSeen || !atEnd || frame == nil || [frameData length] == 0 || self->_imageHeader == nil)
                return false;
            [frame setObject:[frameData copy] forKeyedSubscript:@"bytes"];
            [frames addObject:frame];
            if ([frames count] == expectedFrames)
            {
                self->_commonChunks = commonChunks;
                self->_frames = frames;
                return true;
            }
            return false;
        }
        else if (!seenIDAT && (type == OGSceneFourCC('P', 'L', 'T', 'E') || type == OGSceneFourCC('t', 'R', 'N', 'S') || type == OGSceneFourCC('g', 'A', 'M', 'A') || type == OGSceneFourCC('s', 'R', 'G', 'B') || type == OGSceneFourCC('i', 'C', 'C', 'P') || type == OGSceneFourCC('c', 'H', 'R', 'M')))
        {
            [commonChunks appendBytes:bytes + offset length:length + 12];
        }
        offset += length + 12;
    }
    return false;
}

- (char)prepareGIF
{
    self->_gifSource = CGImageSourceCreateWithData((__bridge CFDataRef)self->_sourceData, NULL);
    if (self->_gifSource == NULL)
        return false;
    size_t count = CGImageSourceGetCount(self->_gifSource);
    if (count == 0 || count > 600)
        return false;
    CFDictionaryRef propertiesRef = CGImageSourceCopyProperties(self->_gifSource, NULL);
    if (propertiesRef == NULL)
        return false;
    NSDictionary *properties = (__bridge NSDictionary *)propertiesRef;
    self->_sourceWidth = (unsigned int)[[properties objectForKeyedSubscript:(id)kCGImagePropertyPixelWidth] unsignedIntegerValue];
    self->_sourceHeight = (unsigned int)[[properties objectForKeyedSubscript:(id)kCGImagePropertyPixelHeight] unsignedIntegerValue];
    NSMutableArray *frames = [NSMutableArray arrayWithCapacity:count];
    for (size_t index = 0; index < count; index++)
    {
        CFDictionaryRef framePropertiesRef = CGImageSourceCopyPropertiesAtIndex(self->_gifSource, index, NULL);
        if (framePropertiesRef == NULL)
        {
            CFRelease(propertiesRef);
            return false;
        }
        NSDictionary *frameProperties = (__bridge NSDictionary *)framePropertiesRef;
        if (index == 0 && (self->_sourceWidth == 0 || self->_sourceHeight == 0))
        {
            self->_sourceWidth = (unsigned int)[[frameProperties objectForKeyedSubscript:(id)kCGImagePropertyPixelWidth] unsignedIntegerValue];
            self->_sourceHeight = (unsigned int)[[frameProperties objectForKeyedSubscript:(id)kCGImagePropertyPixelHeight] unsignedIntegerValue];
        }
        NSDictionary *gifProperties = [frameProperties objectForKeyedSubscript:(id)kCGImagePropertyGIFDictionary];
        double delay = [[gifProperties objectForKeyedSubscript:(id)kCGImagePropertyGIFUnclampedDelayTime] doubleValue];
        if (delay == 0.0)
            delay = [[gifProperties objectForKeyedSubscript:(id)kCGImagePropertyGIFDelayTime] doubleValue];
        if (delay <= 0.02)
            delay = 0.02;
        self->_duration += delay;
        NSDictionary *frame = @{
            @"index": @(index),
            @"x": @0,
            @"y": @0,
            @"width": @(self->_sourceWidth),
            @"height": @(self->_sourceHeight),
            @"delay": @(delay),
            @"blend": @NO,
            @"dispose": @0
        };
        [frames addObject:frame];
        CFRelease(framePropertiesRef);
    }
    CFRelease(propertiesRef);
    self->_frames = frames;
    return self->_sourceWidth != 0 && self->_sourceHeight != 0 && self->_sourceWidth <= 0x2000 && self->_sourceHeight <= 0x2000;
}

- (CGImageRef)copyFrameImage:(NSDictionary *)frame
{
    unsigned int width = self->_width;
    unsigned int height = self->_height;
    TGAnimatedStickerTier tier = TGAnimatedStickerCurrentTier();
    unsigned int maxPixelSize = (unsigned int)tier.maximumPixelSide;
    if (width < height)
        width = height;
    if (width > maxPixelSize)
        width = maxPixelSize;
    if (width <= 1)
        width = 1;
    NSDictionary *options = @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform: @NO,
        (id)kCGImageSourceThumbnailMaxPixelSize: @(width)
    };
    if (self->_gifSource != NULL)
    {
        size_t index = [[frame objectForKeyedSubscript:@"index"] unsignedIntegerValue];
        return CGImageSourceCreateThumbnailAtIndex(self->_gifSource, index, (__bridge CFDictionaryRef)options);
    }
    if (self->_isAPNG)
    {
        NSMutableData *data = [NSMutableData dataWithBytes:"\x89PNG\r\n\x1A\n" length:8];
        uint8_t header[13];
        memcpy(header, [self->_imageHeader bytes], 13);
        uint32_t frameWidth = [[frame objectForKeyedSubscript:@"width"] unsignedIntValue];
        uint32_t frameHeight = [[frame objectForKeyedSubscript:@"height"] unsignedIntValue];
        header[0] = (uint8_t)(frameWidth >> 24);
        header[1] = (uint8_t)(frameWidth >> 16);
        header[2] = (uint8_t)(frameWidth >> 8);
        header[3] = (uint8_t)frameWidth;
        header[4] = (uint8_t)(frameHeight >> 24);
        header[5] = (uint8_t)(frameHeight >> 16);
        header[6] = (uint8_t)(frameHeight >> 8);
        header[7] = (uint8_t)frameHeight;
        OGSceneAppendChunk(data, "IHDR", header, 13);
        [data appendData:self->_commonChunks];
        NSData *frameBytes = [frame objectForKeyedSubscript:@"bytes"];
        OGSceneAppendChunk(data, "IDAT", [frameBytes bytes], [frameBytes length]);
        OGSceneAppendChunk(data, "IEND", NULL, 0);
        CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
        if (source == NULL)
            return NULL;
        CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
        CFRelease(source);
        return image;
    }
    NSData *frameBytes = [frame objectForKeyedSubscript:@"bytes"];
    int frameWidth = 0;
    int frameHeight = 0;
    if (WebPGetInfo([frameBytes bytes], [frameBytes length], &frameWidth, &frameHeight) == 0)
        return NULL;
    if (frameWidth < 1 || frameHeight < 1)
        return NULL;
    if (frameWidth != [[frame objectForKeyedSubscript:@"width"] intValue] || frameHeight != [[frame objectForKeyedSubscript:@"height"] intValue])
        return NULL;
    unsigned int targetWidth = (unsigned int)ceil((double)(self->_width * (unsigned int)frameWidth) / (double)self->_sourceWidth);
    unsigned int targetHeight = (unsigned int)ceil((double)(self->_height * (unsigned int)frameHeight) / (double)self->_sourceHeight);
    if (targetWidth > (unsigned int)frameWidth)
        targetWidth = (unsigned int)frameWidth;
    if (targetWidth <= 1)
        targetWidth = 1;
    if (targetHeight > (unsigned int)frameHeight)
        targetHeight = (unsigned int)frameHeight;
    if (targetHeight <= 1)
        targetHeight = 1;
    NSMutableData *output = [NSMutableData dataWithLength:(NSUInteger)4 * targetWidth * targetHeight];
    WebPDecoderConfig config;
    if (WebPInitDecoderConfig(&config) == 0)
        return NULL;
    config.options.use_scaling = 1;
    config.options.scaled_width = (int)targetWidth;
    config.options.scaled_height = (int)targetHeight;
    config.output.colorspace = MODE_BGRA;
    config.output.is_external_memory = 1;
    config.output.u.RGBA.rgba = [output mutableBytes];
    config.output.u.RGBA.stride = 4 * targetWidth;
    config.output.u.RGBA.size = [output length];
    VP8StatusCode status = WebPDecode([frameBytes bytes], [frameBytes length], &config);
    WebPFreeDecBuffer(&config.output);
    if (status != VP8_STATUS_OK)
        return NULL;
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)output);
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGImageRef image = CGImageCreate(targetWidth, targetHeight, 8, 32, 4 * targetWidth, colorSpace, 0x4003, provider, NULL, false, kCGRenderingIntentDefault);
    CGColorSpaceRelease(colorSpace);
    CGDataProviderRelease(provider);
    return image;
}

- (double)duration
{
    return self->_duration;
}

- (bool)hasAlpha
{
    return true;
}

- (unsigned int)memoryCost
{
    return 8 * self->_height * self->_width + 2 * (unsigned int)[self->_sourceData length];
}

- (bool)renderAtTime:(double)time intoBGRA:(char *)bgra cancelled:(bool (^)(void))cancelled
{
    if (bgra == NULL || self->_context == NULL)
        return false;
    double duration = self->_duration;
    double position = fmod(MAX(time, 0.0), duration);
    NSArray *frames = self->_frames;
    NSUInteger frameCount = [frames count];
    unsigned int target = 0;
    for (NSUInteger index = 0; index < frameCount; index++)
    {
        target = (unsigned int)index;
        double delay = [[[frames objectAtIndexedSubscript:index] objectForKeyedSubscript:@"delay"] doubleValue];
        position -= delay;
        if (position < 0.0)
            break;
    }
    if ((int)target == self->_renderedIndex)
    {
        memcpy(bgra, [self->_output bytes], [self->_output length]);
        return true;
    }
    if ((int)target < self->_renderedIndex)
    {
        CGContextClearRect(self->_context, CGRectMake(0.0, 0.0, self->_width, self->_height));
        if (self->_isWebP)
            OGSceneFillBackground(self->_context, self->_background, CGRectMake(0.0, 0.0, self->_width, self->_height));
        self->_renderedIndex = -1;
    }
    double scaleX = (double)(float)((float)self->_width / (float)self->_sourceWidth);
    double scaleY = (double)(float)((float)self->_height / (float)self->_sourceHeight);
    for (unsigned int index = (unsigned int)(self->_renderedIndex + 1); index <= target; index++)
    {
        if (cancelled != NULL && cancelled())
            return false;
        NSDictionary *frame = [frames objectAtIndexedSubscript:index];
        double frameX = [[frame objectForKeyedSubscript:@"x"] doubleValue];
        double frameY = [[frame objectForKeyedSubscript:@"y"] doubleValue];
        double frameWidth = [[frame objectForKeyedSubscript:@"width"] doubleValue];
        double frameHeight = [[frame objectForKeyedSubscript:@"height"] doubleValue];
        CGRect dest = CGRectMake((CGFloat)(scaleX * frameX), (CGFloat)(scaleY * ((double)self->_sourceHeight - frameY - frameHeight)), (CGFloat)(scaleX * frameWidth), (CGFloat)(scaleY * frameHeight));
        int dispose = [[frame objectForKeyedSubscript:@"dispose"] intValue];
        NSMutableData *saved = nil;
        if (dispose == 2)
            saved = [self->_canvas copy];
        if (![[frame objectForKeyedSubscript:@"blend"] boolValue])
            CGContextClearRect(self->_context, dest);
        CGImageRef image = [self copyFrameImage:frame];
        if (image == NULL)
            return false;
        CGContextDrawImage(self->_context, dest, image);
        CGImageRelease(image);
        if (index == target)
            memcpy([self->_output mutableBytes], [self->_canvas bytes], [self->_canvas length]);
        if (dispose == 2)
        {
            if (saved != nil)
                memcpy([self->_canvas mutableBytes], [saved bytes], [saved length]);
        }
        else if (dispose == 1)
        {
            CGContextClearRect(self->_context, dest);
            if (self->_isWebP)
                OGSceneFillBackground(self->_context, self->_background, dest);
        }
        self->_renderedIndex = (int)index;
    }
    memcpy(bgra, [self->_output bytes], [self->_output length]);
    return true;
}

@end

#endif
