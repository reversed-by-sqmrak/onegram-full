#import "OGMediaCompressionTask.h"

#if OG_PLUGINS_AVAILABLE

#import <AVFoundation/AVFoundation.h>

static NSMutableSet *OGMediaCompressionActiveTasks(void)
{
    static NSMutableSet *tasks = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        tasks = [[NSMutableSet alloc] init];
    });
    return tasks;
}

@implementation OGMediaCompressionTask

- (void)complete:(NSString *)path error:(NSString *)error
{
    @synchronized(self)
    {
        if (self.finished)
            return;
        self.finished = true;
    }

    NSString *result = path;
    NSString *resultError = error;
    if (self.cancelled)
    {
        result = nil;
        resultError = @"Video compression cancelled";
    }
    if (result == nil)
        [[NSFileManager defaultManager] removeItemAtPath:self.destination error:nil];

    dispatch_async(dispatch_get_main_queue(), ^
    {
        void (^completion)(NSString *, NSString *) = self.completion;
        self.completion = nil;
        self.exporter = nil;
        if (completion != nil)
            completion(result, resultError);
        [OGMediaCompressionActiveTasks() removeObject:self];
    });
}

- (void)prepare
{
    @autoreleasepool
    {
        if (self.cancelled)
        {
            [self complete:nil error:@"Video compression cancelled"];
            return;
        }

        NSURL *url = [NSURL fileURLWithPath:self.source];
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:nil];
        NSArray *videoTracks = [asset tracksWithMediaType:AVMediaTypeVideo];
        if (videoTracks.count == 0 || CMTimeCompare(asset.duration, kCMTimeZero) <= 0)
        {
            [self complete:nil error:@"Input video has no decodable track"];
            return;
        }

        AVAsset *exportAsset = asset;
        if (!self.includeAudio)
        {
            AVMutableComposition *composition = [AVMutableComposition composition];
            AVMutableCompositionTrack *videoTrack = [composition addMutableTrackWithMediaType:AVMediaTypeVideo preferredTrackID:0];
            AVAssetTrack *sourceTrack = [videoTracks objectAtIndex:0];
            NSError *insertError = nil;
            if (![videoTrack insertTimeRange:CMTimeRangeMake(kCMTimeZero, asset.duration) ofTrack:sourceTrack atTime:kCMTimeZero error:&insertError])
            {
                [self complete:nil error:insertError.localizedDescription ?: @"Could not read video track"];
                return;
            }
            videoTrack.preferredTransform = sourceTrack.preferredTransform;
            exportAsset = composition;
        }

        NSArray *presets = [AVAssetExportSession exportPresetsCompatibleWithAsset:exportAsset];
        NSString *preset = nil;
        if ([presets containsObject:AVAssetExportPreset1280x720])
            preset = AVAssetExportPreset1280x720;
        else if ([presets containsObject:AVAssetExportPresetMediumQuality])
            preset = AVAssetExportPresetMediumQuality;
        if (preset == nil)
        {
            [self complete:nil error:@"No compatible H.264 export preset on this device"];
            return;
        }

        AVAssetExportSession *exportSession = [[AVAssetExportSession alloc] initWithAsset:exportAsset presetName:preset];
        if (exportSession == nil || ![[exportSession supportedFileTypes] containsObject:AVFileTypeMPEG4])
        {
            [self complete:nil error:@"MP4 export is unsupported on this device"];
            return;
        }

        exportSession.outputFileType = AVFileTypeMPEG4;
        exportSession.outputURL = [NSURL fileURLWithPath:self.destination];
        exportSession.shouldOptimizeForNetworkUse = true;

        @synchronized(self)
        {
            if (self.cancelled)
            {
                [self complete:nil error:@"Video compression cancelled"];
                return;
            }
            self.exporter = exportSession;
        }

        [exportSession exportAsynchronouslyWithCompletionHandler:^
        {
            if (exportSession.status == AVAssetExportSessionStatusCompleted)
            {
                NSFileManager *fileManager = [NSFileManager defaultManager];
                NSDictionary *sourceAttributes = [fileManager attributesOfItemAtPath:self.source error:nil];
                NSDictionary *destinationAttributes = [fileManager attributesOfItemAtPath:self.destination error:nil];
                unsigned long long sourceSize = [[sourceAttributes objectForKey:NSFileSize] unsignedLongLongValue];
                unsigned long long destinationSize = [[destinationAttributes objectForKey:NSFileSize] unsignedLongLongValue];
                if (destinationSize != 0 && (double)destinationSize < (double)sourceSize * 0.9)
                {
                    [self complete:self.destination error:nil];
                }
                else
                {
                    [fileManager removeItemAtPath:self.destination error:nil];
                    [self complete:self.source error:nil];
                }
            }
            else
            {
                [self complete:nil error:exportSession.error.localizedDescription ?: @"Video export failed"];
            }
        }];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300000000000LL), dispatch_get_global_queue(0, 0), ^
        {
            if (!self.finished)
            {
                [self cancel];
                [self complete:nil error:@"Video compression timed out"];
            }
        });
    }
}

- (void)start
{
    [OGMediaCompressionActiveTasks() addObject:self];
    dispatch_async(dispatch_get_global_queue(0, 0), ^
    {
        [self prepare];
    });
}

- (void)cancel
{
    self.cancelled = true;
    if (self.exporter != nil)
        [self.exporter cancelExport];
}

@end

#endif
