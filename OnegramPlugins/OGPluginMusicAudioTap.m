#import "OGPluginMusicAudioTap.h"

#if OG_PLUGINS_AVAILABLE

#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 60000

#import <MediaToolbox/MTAudioProcessingTap.h>
#import <dispatch/dispatch.h>
#import <dlfcn.h>
#import <math.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>

#import "OGPluginMusicSpectrum.h"

typedef struct
{
    AudioStreamBasicDescription format;
    uint8_t supported;
} OGPluginMusicAudioTapStorage;

typedef OSStatus (*OGPluginMusicAudioTapCreateFunction)(CFAllocatorRef, const MTAudioProcessingTapCallbacks *, MTAudioProcessingTapCreationFlags, MTAudioProcessingTapRef *);
typedef OSStatus (*OGPluginMusicAudioTapGetSourceAudioFunction)(MTAudioProcessingTapRef, CMItemCount, AudioBufferList *, MTAudioProcessingTapFlags *, CMTimeRange *, CMItemCount *);
typedef void *(*OGPluginMusicAudioTapGetStorageFunction)(MTAudioProcessingTapRef);

static dispatch_once_t OGPluginMusicAudioTapOnce;
static OGPluginMusicAudioTapCreateFunction OGPluginMusicAudioTapCreate = NULL;
static OGPluginMusicAudioTapGetSourceAudioFunction OGPluginMusicAudioTapGetSourceAudio = NULL;
static OGPluginMusicAudioTapGetStorageFunction OGPluginMusicAudioTapGetStorage = NULL;
static char OGPluginMusicAudioTapAssociationKey;

static bool OGPluginMusicAudioTapAvailable(void)
{
    if ([[UIDevice currentDevice].systemVersion intValue] < 6)
        return false;

    dispatch_once(&OGPluginMusicAudioTapOnce, ^
    {
        void *handle = dlopen("/System/Library/Frameworks/MediaToolbox.framework/MediaToolbox", RTLD_NOW | RTLD_LOCAL);
        if (handle == NULL)
            return;
        OGPluginMusicAudioTapCreate = (OGPluginMusicAudioTapCreateFunction)dlsym(handle, "MTAudioProcessingTapCreate");
        OGPluginMusicAudioTapGetSourceAudio = (OGPluginMusicAudioTapGetSourceAudioFunction)dlsym(handle, "MTAudioProcessingTapGetSourceAudio");
        OGPluginMusicAudioTapGetStorage = (OGPluginMusicAudioTapGetStorageFunction)dlsym(handle, "MTAudioProcessingTapGetStorage");
    });

    return OGPluginMusicAudioTapCreate != NULL && OGPluginMusicAudioTapGetSourceAudio != NULL && OGPluginMusicAudioTapGetStorage != NULL;
}

static int16_t OGPluginMusicAudioTapReadSample(AudioBuffer *buffer, uint32_t index, bool isFloat)
{
    if (buffer == NULL || buffer->mData == NULL)
        return 0;

    uint32_t shift = isFloat ? 2 : 1;
    if ((buffer->mDataByteSize >> shift) <= index)
        return 0;

    if (isFloat)
    {
        float value = ((const float *)buffer->mData)[index];
        if (isnan(value) || fabsf(value) == INFINITY)
            return 0;
        value = fminf(1.0f, value);
        value = fmaxf(-1.0f, value);
        return (int16_t)lrintf(value * 32768.0f);
    }

    return ((const int16_t *)buffer->mData)[index];
}

static void OGPluginMusicAudioTapInit(MTAudioProcessingTapRef tap, void *clientInfo, void **tapStorageOut)
{
    (void)tap;
    *tapStorageOut = clientInfo;
}

static void OGPluginMusicAudioTapFinalize(MTAudioProcessingTapRef tap)
{
    if (OGPluginMusicAudioTapGetStorage != NULL)
    {
        void *storage = OGPluginMusicAudioTapGetStorage(tap);
        free(storage);
    }
}

static void OGPluginMusicAudioTapPrepare(MTAudioProcessingTapRef tap, CMItemCount maxFrames, const AudioStreamBasicDescription *processingFormat)
{
    (void)maxFrames;
    OGPluginMusicAudioTapStorage *storage = (OGPluginMusicAudioTapStorage *)OGPluginMusicAudioTapGetStorage(tap);
    if (storage == NULL || processingFormat == NULL)
        return;

    storage->format = *processingFormat;
    bool supported = false;
    if (processingFormat->mFormatID == kAudioFormatLinearPCM &&
        processingFormat->mChannelsPerFrame != 0 &&
        processingFormat->mChannelsPerFrame <= 2 &&
        processingFormat->mBitsPerChannel == 16)
    {
        supported = (processingFormat->mFormatFlags & kAudioFormatFlagIsSignedInteger) != 0;
    }
    if (processingFormat->mBitsPerChannel == 32 &&
        (processingFormat->mFormatFlags & kAudioFormatFlagIsFloat) != 0 &&
        processingFormat->mFormatID == kAudioFormatLinearPCM &&
        processingFormat->mChannelsPerFrame <= 2)
    {
        supported = true;
    }
    storage->supported = supported ? 1 : 0;
}

static void OGPluginMusicAudioTapUnprepare(MTAudioProcessingTapRef tap)
{
    OGPluginMusicAudioTapStorage *storage = (OGPluginMusicAudioTapStorage *)OGPluginMusicAudioTapGetStorage(tap);
    if (storage != NULL)
        storage->supported = 0;
}

static void OGPluginMusicAudioTapProcess(MTAudioProcessingTapRef tap, CMItemCount numberFrames, MTAudioProcessingTapFlags flags, AudioBufferList *bufferListInOut, CMItemCount *numberFramesOut, MTAudioProcessingTapFlags *flagsOut)
{
    (void)flags;
    CMTimeRange timeRange = kCMTimeRangeZero;
    if (OGPluginMusicAudioTapGetSourceAudio(tap, numberFrames, bufferListInOut, flagsOut, &timeRange, numberFramesOut) != noErr)
        return;

    OGPluginMusicAudioTapStorage *storage = (OGPluginMusicAudioTapStorage *)OGPluginMusicAudioTapGetStorage(tap);
    if (storage == NULL || !storage->supported)
        return;

    CMItemCount frames = numberFramesOut != NULL ? *numberFramesOut : 0;
    if (frames < 256 || bufferListInOut == NULL || bufferListInOut->mNumberBuffers == 0)
        return;

    uint32_t channels = storage->format.mChannelsPerFrame;
    bool isFloat = storage->format.mBitsPerChannel == 32;
    bool nonInterleaved = (storage->format.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0;
    if (nonInterleaved && bufferListInOut->mNumberBuffers < channels)
        return;

    uint32_t step = 1;
    if (frames / 256 > 1)
        step = (uint32_t)(frames / 256);

    AudioBuffer *firstBuffer = &bufferListInOut->mBuffers[0];
    AudioBuffer *secondBuffer = firstBuffer;
    if (channels == 2 && nonInterleaved)
        secondBuffer = &bufferListInOut->mBuffers[1];

    int16_t samples[256];
    uint32_t frameIndex = 0;
    for (uint32_t index = 0; index != 256; index++)
    {
        uint32_t sampleIndex = frameIndex;
        if (sampleIndex > (uint32_t)(frames - 1))
            sampleIndex = (uint32_t)(frames - 1);

        uint32_t firstIndex = sampleIndex;
        if (!nonInterleaved)
            firstIndex = sampleIndex * channels;
        int16_t first = OGPluginMusicAudioTapReadSample(firstBuffer, firstIndex, isFloat);

        int16_t second = first;
        if (channels == 2)
        {
            uint32_t secondIndex = sampleIndex;
            if (!nonInterleaved)
                secondIndex = (2 * sampleIndex) | 1;
            second = OGPluginMusicAudioTapReadSample(secondBuffer, secondIndex, isFloat);
        }

        samples[index] = (int16_t)(((int)first + (int)second) / 2);
        if (index == 255)
            break;
        frameIndex += step;
    }

    OGPluginMusicSpectrumSubmitPCM(samples, 256, 1);
}

void OGPluginMusicAudioTapAttach(AVPlayerItem *item)
{
    if (item == nil || !OGPluginMusicAudioTapAvailable())
        return;

    @synchronized (item)
    {
        if (objc_getAssociatedObject(item, &OGPluginMusicAudioTapAssociationKey) != nil)
            return;
        objc_setAssociatedObject(item, &OGPluginMusicAudioTapAssociationKey, @1, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    __weak AVPlayerItem *weakItem = item;
    [[item asset] loadValuesAsynchronouslyForKeys:@[@"tracks"] completionHandler:^
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            AVPlayerItem *strongItem = weakItem;
            if (strongItem == nil)
                return;

            if ([[strongItem asset] statusOfValueForKey:@"tracks" error:NULL] == AVKeyValueStatusLoaded &&
                OGPluginMusicAudioTapAvailable())
            {
                NSArray *audioTracks = [[strongItem asset] tracksWithMediaType:AVMediaTypeAudio];
                if (audioTracks.count != 0)
                {
                    OGPluginMusicAudioTapStorage *storage = calloc(1, sizeof(*storage));
                    if (storage != NULL)
                    {
                        MTAudioProcessingTapCallbacks callbacks;
                        callbacks.version = kMTAudioProcessingTapCallbacksVersion_0;
                        callbacks.clientInfo = storage;
                        callbacks.init = OGPluginMusicAudioTapInit;
                        callbacks.finalize = OGPluginMusicAudioTapFinalize;
                        callbacks.prepare = OGPluginMusicAudioTapPrepare;
                        callbacks.unprepare = OGPluginMusicAudioTapUnprepare;
                        callbacks.process = OGPluginMusicAudioTapProcess;

                        MTAudioProcessingTapRef tap = NULL;
                        OSStatus status = OGPluginMusicAudioTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap);
                        if (status == noErr && tap != NULL)
                        {
                            AVAssetTrack *track = [audioTracks objectAtIndex:0];
                            AVMutableAudioMixInputParameters *inputParameters = [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:track];
                            if (inputParameters != nil)
                            {
                                [inputParameters setAudioTapProcessor:tap];
                                AVMutableAudioMix *audioMix = [AVMutableAudioMix audioMix];
                                NSArray *existingInputParameters = [[strongItem audioMix] inputParameters];
                                NSMutableArray *inputParametersArray = existingInputParameters != nil ? [NSMutableArray arrayWithArray:existingInputParameters] : [NSMutableArray array];
                                [inputParametersArray addObject:inputParameters];
                                [audioMix setInputParameters:inputParametersArray];
                                [strongItem setAudioMix:audioMix];
                                objc_setAssociatedObject(strongItem, &OGPluginMusicAudioTapAssociationKey, @2, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                            }
                            CFRelease(tap);
                        }
                        else
                        {
                            free(storage);
                        }
                    }
                }
            }

            id marker = objc_getAssociatedObject(strongItem, &OGPluginMusicAudioTapAssociationKey);
            if ([marker integerValue] != 2)
                objc_setAssociatedObject(strongItem, &OGPluginMusicAudioTapAssociationKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        });
    }];
}

#endif

#endif
