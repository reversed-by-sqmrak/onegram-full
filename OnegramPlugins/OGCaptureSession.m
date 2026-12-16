#import "OGCaptureSession.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import <MobileCoreServices/MobileCoreServices.h>
#import <zlib.h>
#import <arpa/inet.h>

#import "OGProfileSupport.h"

static NSData *OGCapturePNGData(CGImageRef image)
{
    NSMutableData *data = [[NSMutableData alloc] init];
    CGImageDestinationRef destination = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)data, kUTTypePNG, 1, NULL);
    if (destination == NULL)
        return nil;
    CGImageDestinationAddImage(destination, image, NULL);
    BOOL finalized = CGImageDestinationFinalize(destination);
    CFRelease(destination);
    return finalized ? data : nil;
}

static void OGCaptureAppendUInt32(NSMutableData *data, uint32_t value)
{
    uint32_t big = htonl(value);
    [data appendBytes:&big length:4];
}

static uint32_t OGCaptureReadUInt32(const uint8_t *bytes)
{
    uint32_t value;
    memcpy(&value, bytes, 4);
    return ntohl(value);
}

static NSData *OGCapturePNGChunk(const char *type, NSData *payload)
{
    NSMutableData *chunk = [[NSMutableData alloc] initWithCapacity:payload.length + 12];
    uint32_t length = htonl((uint32_t)payload.length);
    [chunk appendBytes:&length length:4];
    [chunk appendBytes:type length:4];
    [chunk appendData:payload];

    uLong crc = crc32(0, (const Bytef *)type, 4);
    crc = crc32(crc, payload.bytes, (uInt)payload.length);
    uint32_t crcValue = htonl((uint32_t)crc);
    [chunk appendBytes:&crcValue length:4];
    return chunk;
}

@implementation OGCaptureSession

- (void)begin
{
    if (self.cancelled)
        return;

    if (self.scene != nil)
    {
        UIView *sceneView = (UIView *)self.scene;
        sceneView.frame = CGRectMake(0.0f, 0.0f, self.size.width, self.size.height);
        [sceneView layoutIfNeeded];
        [(id<OGPluginSceneViewAccess>)self.scene prepareCaptureAtTime:0.0];
    }

    double now = CACurrentMediaTime();
    self.started = now;
    self.waitingSince = now;
    self.encoder = [[NSOperationQueue alloc] init];
    self.encoder.maxConcurrentOperationCount = 1;
    self.temporary = [self.destination stringByAppendingString:@".partial"];
    [[NSFileManager defaultManager] removeItemAtPath:self.temporary error:nil];
    [self performSelector:@selector(step) withObject:nil afterDelay:0.05];
}

- (void)step
{
    if (self.cancelled)
        return;

    unsigned int index = self.index;
    if (index >= self.count)
    {
        NSOperationQueue *encoder = self.encoder;
        [encoder addOperationWithBlock:^
        {
            [self finishWithError:nil];
        }];
        return;
    }

    if (self.surface != nil)
    {
        double target = (double)index / (double)self.fps;
        double remaining = target - (CACurrentMediaTime() - self.started);
        if (remaining > 0.0)
        {
            double delay = MIN(remaining, 0.1);
            [self performSelector:@selector(step) withObject:nil afterDelay:delay];
            return;
        }
    }

    if (self.waitingIndex != index)
    {
        self.waitingIndex = index;
        self.waitingSince = CACurrentMediaTime();
    }

    if (self.scene != nil)
    {
        [(id<OGPluginSceneViewAccess>)self.scene prepareCaptureAtTime:(double)self.index / (double)self.fps];
        if (![(id<OGPluginSceneViewAccess>)self.scene captureReady])
        {
            if (CACurrentMediaTime() - self.waitingSince <= 3.0)
                [self performSelector:@selector(step) withObject:nil afterDelay:0.05];
            else
                [self finishWithError:@"Scene media could not be prepared for capture"];
            return;
        }
    }

    UIGraphicsBeginImageContextWithOptions(self.size, false, 1.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (context != NULL)
    {
        CALayer *layer = self.scene != nil ? ((UIView *)self.scene).layer : self.surface.layer;
        if (self.surface != nil && layer != nil && layer.bounds.size.width > 0.0f && layer.bounds.size.height > 0.0f)
            CGContextScaleCTM(context, self.size.width / layer.bounds.size.width, self.size.height / layer.bounds.size.height);
        CALayer *renderLayer = layer.presentationLayer != nil ? layer.presentationLayer : layer;
        [renderLayer renderInContext:context];
    }

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    CGImageRef imageRef = image.CGImage;
    if (imageRef != NULL)
    {
        CGImageRef copy = CGImageCreateCopy(imageRef);
        UIGraphicsEndImageContext();
        if (copy != NULL)
        {
            unsigned int frameIndex = self.index;
            self.index = frameIndex + 1;
            NSOperationQueue *encoder = self.encoder;
            [encoder addOperationWithBlock:^
            {
                [self encodeImage:copy index:frameIndex];
                CGImageRelease(copy);
                dispatch_async(dispatch_get_main_queue(), ^
                {
                    [self step];
                });
            }];
            return;
        }
    }
    else
    {
        UIGraphicsEndImageContext();
    }

    [self finishWithError:@"Scene capture returned no pixels"];
}

- (BOOL)appendAPNG:(CGImageRef)image index:(unsigned int)index
{
    NSData *png = OGCapturePNGData(image);
    const uint8_t *bytes = png.bytes;
    NSUInteger length = png.length;
    if (length < 33 || bytes == NULL)
        return NO;
    if (memcmp(bytes, "\x89PNG\r\n\x1a\n", 8) != 0)
        return NO;
    if (OGCaptureReadUInt32(bytes + 8) != 13 || memcmp(bytes + 12, "IHDR", 4) != 0)
        return NO;

    if (index == 0)
    {
        self.apng = [[NSMutableData alloc] initWithCapacity:4096];
        [self.apng appendBytes:bytes length:8];
        [self.apng appendBytes:bytes + 8 length:25];

        NSMutableData *animationControl = [[NSMutableData alloc] init];
        OGCaptureAppendUInt32(animationControl, self.count);
        OGCaptureAppendUInt32(animationControl, 0);
        [self.apng appendData:OGCapturePNGChunk("acTL", animationControl)];
    }

    NSMutableData *frameControl = [[NSMutableData alloc] init];
    OGCaptureAppendUInt32(frameControl, self.sequence++);
    OGCaptureAppendUInt32(frameControl, (uint32_t)self.size.width);
    OGCaptureAppendUInt32(frameControl, (uint32_t)self.size.height);
    OGCaptureAppendUInt32(frameControl, 0);
    OGCaptureAppendUInt32(frameControl, 0);
    uint16_t delayNumerator = htons(1);
    uint16_t delayDenominator = htons((uint16_t)self.fps);
    [frameControl appendBytes:&delayNumerator length:2];
    [frameControl appendBytes:&delayDenominator length:2];
    uint8_t disposeOperation = 0;
    uint8_t blendOperation = 0;
    [frameControl appendBytes:&disposeOperation length:1];
    [frameControl appendBytes:&blendOperation length:1];
    [self.apng appendData:OGCapturePNGChunk("fcTL", frameControl)];

    BOOL found = NO;
    NSUInteger offset = 33;
    while (offset + 12 <= length)
    {
        uint32_t chunkLength = OGCaptureReadUInt32(bytes + offset);
        if (chunkLength > length - 12 - offset)
            return NO;
        if (memcmp(bytes + offset + 4, "IDAT", 4) == 0)
        {
            NSData *payload = [NSData dataWithBytes:bytes + offset + 8 length:chunkLength];
            if (index != 0)
            {
                NSMutableData *frameData = [[NSMutableData alloc] init];
                OGCaptureAppendUInt32(frameData, self.sequence++);
                [frameData appendData:payload];
                [self.apng appendData:OGCapturePNGChunk("fdAT", frameData)];
            }
            else
            {
                [self.apng appendData:OGCapturePNGChunk("IDAT", payload)];
            }
            found = YES;
        }
        offset += chunkLength + 12;
    }

    return found && self.apng.length <= 0x2000000;
}

- (BOOL)appendVideo:(CGImageRef)image index:(unsigned int)index
{
    if (self.writer == nil)
    {
        NSError *error = nil;
        NSURL *url = [NSURL fileURLWithPath:self.temporary];
        AVAssetWriter *writer = [[AVAssetWriter alloc] initWithURL:url fileType:AVFileTypeQuickTimeMovie error:&error];
        self.writer = writer;
        if (writer == nil)
            return NO;

        NSDictionary *outputSettings = @{
            AVVideoCodecKey: AVVideoCodecH264,
            AVVideoWidthKey: @((NSInteger)self.size.width),
            AVVideoHeightKey: @((NSInteger)self.size.height)
        };
        self.writerInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:outputSettings];
        self.writerInput.expectsMediaDataInRealTime = false;

        NSDictionary *bufferAttributes = @{
            (__bridge NSString *)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32ARGB),
            (__bridge NSString *)kCVPixelBufferWidthKey: @((NSInteger)self.size.width),
            (__bridge NSString *)kCVPixelBufferHeightKey: @((NSInteger)self.size.height),
            (__bridge NSString *)kCVPixelBufferCGImageCompatibilityKey: @YES,
            (__bridge NSString *)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES
        };
        self.adaptor = [AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:self.writerInput sourcePixelBufferAttributes:bufferAttributes];
        [self.writer addInput:self.writerInput];
        if (![self.writer startWriting])
            return NO;
        [self.writer startSessionAtSourceTime:kCMTimeZero];
    }

    if (self.adaptor.pixelBufferPool == NULL)
        return NO;

    CVPixelBufferRef pixelBuffer = NULL;
    if (CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, self.adaptor.pixelBufferPool, &pixelBuffer) != kCVReturnSuccess)
        return NO;

    CVPixelBufferLockBaseAddress(pixelBuffer, 0);
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    void *baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer);
    size_t bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer);
    CGContextRef context = CGBitmapContextCreate(baseAddress, (size_t)(uint32_t)self.size.width, (size_t)(uint32_t)self.size.height, 8, bytesPerRow, colorSpace, kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(colorSpace);

    BOOL appended = NO;
    if (context != NULL)
    {
        CGContextTranslateCTM(context, 0.0, self.size.height);
        CGContextScaleCTM(context, 1.0, -1.0);
        CGContextDrawImage(context, CGRectMake(0.0f, 0.0f, self.size.width, self.size.height), image);
        CGContextRelease(context);
        CVPixelBufferUnlockBaseAddress(pixelBuffer, 0);

        CFTimeInterval start = CACurrentMediaTime();
        while (!self.writerInput.isReadyForMoreMediaData)
        {
            if (CACurrentMediaTime() - start >= 5.0)
                break;
            if (self.cancelled)
                break;
            [NSThread sleepForTimeInterval:0.01];
        }

        if (!self.cancelled && self.writerInput.isReadyForMoreMediaData)
        {
            CMTime presentationTime = CMTimeMake(index, (int32_t)self.fps);
            appended = [self.adaptor appendPixelBuffer:pixelBuffer withPresentationTime:presentationTime];
        }
    }
    else
    {
        CVPixelBufferUnlockBaseAddress(pixelBuffer, 0);
    }
    CVPixelBufferRelease(pixelBuffer);
    return appended;
}

- (void)encodeImage:(CGImageRef)image index:(unsigned int)index
{
    if (self.cancelled)
        return;

    if ([self.format isEqualToString:@"png"])
    {
        NSData *data = OGCapturePNGData(image);
        BOOL success = data != nil && [data writeToFile:self.temporary atomically:true];
        if (!success)
        {
            self.cancelled = true;
            [self finishWithError:@"Media encoder failed"];
        }
        return;
    }

    if ([self.format isEqualToString:@"gif"])
    {
        if (self.gif == NULL)
        {
            NSURL *url = [NSURL fileURLWithPath:self.temporary];
            self.gif = CGImageDestinationCreateWithURL((__bridge CFURLRef)url, kUTTypeGIF, self.count, NULL);
        }
        if (self.gif == NULL)
        {
            self.cancelled = true;
            [self finishWithError:@"Media encoder failed"];
            return;
        }
        NSDictionary *properties = @{
            (__bridge NSString *)kCGImagePropertyGIFDictionary: @{
                (__bridge NSString *)kCGImagePropertyGIFDelayTime: @(1.0 / (double)self.fps)
            }
        };
        CGImageDestinationAddImage(self.gif, image, (__bridge CFDictionaryRef)properties);
        return;
    }

    BOOL success = NO;
    if ([self.format isEqualToString:@"apng"])
        success = [self appendAPNG:image index:index];
    else
        success = [self appendVideo:image index:index];
    if (!success)
    {
        self.cancelled = true;
        [self finishWithError:@"Media encoder failed"];
    }
}

- (void)finishWithError:(NSString *)error
{
    @synchronized(self)
    {
        if (self.finished)
            return;
        self.finished = true;
    }

    NSString *finalError = error;
    if (finalError == nil)
    {
        if (self.cancelled)
        {
            finalError = @"Scene capture cancelled";
        }
        else if (self.gif != NULL)
        {
            if (!CGImageDestinationFinalize(self.gif))
                finalError = @"GIF encoding failed";
        }
    }

    if (self.gif != NULL)
    {
        CFRelease(self.gif);
        self.gif = NULL;
    }

    if (self.writer != nil)
    {
        if (finalError != nil)
        {
            [self.writer cancelWriting];
        }
        else
        {
            [self.writerInput markAsFinished];
            if (!([self.writer finishWriting] && self.writer.status == AVAssetWriterStatusCompleted))
                finalError = @"Video encoding failed";
        }
    }

    if (finalError == nil && [self.format isEqualToString:@"apng"])
    {
        [self.apng appendData:OGCapturePNGChunk("IEND", [NSData data])];
        if (![self.apng writeToFile:self.temporary atomically:true])
            finalError = @"APNG encoding failed";
        self.apng = nil;
    }

    if (finalError == nil)
    {
        if (![[NSFileManager defaultManager] moveItemAtPath:self.temporary toPath:self.destination error:nil])
            finalError = @"Could not save captured media";
    }

    if (finalError != nil)
        [[NSFileManager defaultManager] removeItemAtPath:self.temporary error:nil];

    dispatch_async(dispatch_get_main_queue(), ^
    {
        if (self.scene != nil)
        {
            [(id<OGPluginSceneViewAccess>)self.scene stop];
            self.scene = nil;
        }
        self.surface = nil;
        void (^completion)(NSString *) = self.completion;
        self.completion = nil;
        if (completion != nil)
            completion(finalError == nil ? self.destination : nil);
    });
}

- (void)cancel
{
    if (self.finished)
        return;
    self.cancelled = true;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(step) object:nil];
    NSOperationQueue *encoder = self.encoder;
    [encoder addOperationWithBlock:^
    {
        [self finishWithError:@"Scene capture cancelled"];
    }];
}

- (void)dealloc
{
    if (self.gif != NULL)
    {
        CFRelease(self.gif);
        self.gif = NULL;
    }
}

@end

#endif
