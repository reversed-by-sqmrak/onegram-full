#import "OGPluginMusicSpectrum.h"

#if OG_PLUGINS_AVAILABLE

#import <Accelerate/Accelerate.h>
#import <QuartzCore/QuartzCore.h>
#import <dispatch/dispatch.h>
#import <dlfcn.h>
#import <math.h>
#import <pthread.h>
#import <string.h>

typedef void (*OGPluginMusicSpectrumFFTZipFunction)(FFTSetup, DSPSplitComplex *, vDSP_Stride, vDSP_Length, FFTDirection);
typedef FFTSetup (*OGPluginMusicSpectrumFFTSetupCreateFunction)(vDSP_Length, FFTRadix);

static dispatch_once_t OGPluginMusicSpectrumQueueOnce;
static dispatch_queue_t OGPluginMusicSpectrumQueue = NULL;

static volatile int32_t OGPluginMusicSpectrumActive = 0;
static volatile int32_t OGPluginMusicSpectrumBusy = 0;
static int32_t OGPluginMusicSpectrumSubmitCount = 0;

static int16_t OGPluginMusicSpectrumSamples[256];
static float OGPluginMusicSpectrumBands[16];
static CFTimeInterval OGPluginMusicSpectrumBandsTime = 0.0;
static pthread_mutex_t OGPluginMusicSpectrumBandsLock = PTHREAD_MUTEX_INITIALIZER;

static dispatch_once_t OGPluginMusicSpectrumFFTOnce;
static FFTSetup OGPluginMusicSpectrumFFTSetup = NULL;
static OGPluginMusicSpectrumFFTZipFunction OGPluginMusicSpectrumFFTZip = NULL;

static void OGPluginMusicSpectrumPrepareFFT(void)
{
    dispatch_once(&OGPluginMusicSpectrumFFTOnce, ^
    {
        void *handle = dlopen("/System/Library/Frameworks/Accelerate.framework/Accelerate", RTLD_LAZY | RTLD_LOCAL);
        if (handle == NULL)
            return;
        OGPluginMusicSpectrumFFTSetupCreateFunction create = (OGPluginMusicSpectrumFFTSetupCreateFunction)dlsym(handle, "vDSP_create_fftsetup");
        OGPluginMusicSpectrumFFTZip = (OGPluginMusicSpectrumFFTZipFunction)dlsym(handle, "vDSP_fft_zip");
        if (create != NULL && OGPluginMusicSpectrumFFTZip != NULL)
            OGPluginMusicSpectrumFFTSetup = create(8, kFFTRadix2);
    });
}

static void OGPluginMusicSpectrumAnalyze(void)
{
    float real[256];
    float imag[256];
    memset(imag, 0, sizeof(imag));
    for (uint32_t index = 0; index != 256; index++)
    {
        float angle = (float)(((float)index / 255.0f) * 6.283185307179586);
        float window = 0.5f - 0.5f * cosf(angle);
        real[index] = ((float)OGPluginMusicSpectrumSamples[index] * 0.000030517578125f) * window;
    }

    OGPluginMusicSpectrumPrepareFFT();

    if (OGPluginMusicSpectrumFFTSetup != NULL && OGPluginMusicSpectrumFFTZip != NULL)
    {
        DSPSplitComplex split;
        split.realp = real;
        split.imagp = imag;
        OGPluginMusicSpectrumFFTZip(OGPluginMusicSpectrumFFTSetup, &split, 1, 8, kFFTDirection_Forward);
    }
    else
    {
        int j = 0;
        for (int index = 1; index < 256; index++)
        {
            int bit = 128;
            int current = j;
            bool done;
            do
            {
                j = current ^ bit;
                done = (current & bit) == 0;
                bit >>= 1;
                current = j;
            } while (!done);
            if (index < j)
            {
                float temporary = real[index];
                real[index] = real[j];
                real[j] = temporary;
            }
        }

        for (int length = 2; length <= 256; length <<= 1)
        {
            int half = length >> 1;
            float base = (float)(-6.283185307179586 / (double)length);
            for (int start = 0; start < 256; start += length)
            {
                for (int position = 0; position < half; position++)
                {
                    float angle = base * (float)position;
                    float cosine = cosf(angle);
                    float sine = sinf(angle);
                    int first = start + position;
                    int second = first + half;
                    float firstReal = real[first];
                    float firstImag = imag[first];
                    float secondReal = real[second];
                    float secondImag = imag[second];
                    float rotatedReal = cosine * secondReal - sine * secondImag;
                    float rotatedImag = sine * secondReal + cosine * secondImag;
                    real[second] = firstReal - rotatedReal;
                    imag[second] = firstImag - rotatedImag;
                    real[first] = firstReal + rotatedReal;
                    imag[first] = firstImag + rotatedImag;
                }
            }
        }
    }

    float bands[16];
    for (int band = 0; band != 16; band++)
    {
        int lower = (band * band) >> 1;
        int upper = ((band + 1) * (band + 1)) >> 1;
        int upperLimit = upper + 1;
        if (upperLimit > 128)
            upperLimit = 128;
        int count = 0;
        if (lower + 1 < upperLimit)
        {
            int upperMinimum = upper + 1;
            if (upperMinimum < 128)
                upperMinimum = 128;
            count = upper + 128 - upperMinimum - lower;
        }
        float maximum = 0.0f;
        for (int index = 0; index < count; index++)
        {
            int bin = lower + 1 + index;
            float magnitude = sqrtf(real[bin] * real[bin] + imag[bin] * imag[bin]);
            if (magnitude > maximum)
                maximum = magnitude;
        }
        bands[band] = fminf(1.0f, sqrtf(maximum / 28.0f));
    }

    pthread_mutex_lock(&OGPluginMusicSpectrumBandsLock);
    memcpy(OGPluginMusicSpectrumBands, bands, sizeof(bands));
    OGPluginMusicSpectrumBandsTime = CACurrentMediaTime();
    pthread_mutex_unlock(&OGPluginMusicSpectrumBandsLock);

    __sync_synchronize();
    __sync_lock_test_and_set(&OGPluginMusicSpectrumBusy, 0);
    __sync_synchronize();
}

void OGPluginMusicSpectrumSetActive(bool active)
{
    if (active)
    {
        dispatch_once(&OGPluginMusicSpectrumQueueOnce, ^
        {
            OGPluginMusicSpectrumQueue = dispatch_queue_create("onegram.music.spectrum", NULL);
        });
    }

    __sync_synchronize();
    __sync_lock_test_and_set(&OGPluginMusicSpectrumActive, active ? 1 : 0);
    __sync_synchronize();
}

void OGPluginMusicSpectrumSubmitPCM(const int16_t *samples, uint32_t frames, uint32_t channels)
{
    if (OGPluginMusicSpectrumActive == 0 || samples == NULL || frames < 256 || (channels != 1 && channels != 2))
        return;

    uint32_t count = (uint32_t)__sync_fetch_and_add(&OGPluginMusicSpectrumSubmitCount, 1) + 1;
    if ((count & 7) != 0)
        return;

    if (!__sync_bool_compare_and_swap(&OGPluginMusicSpectrumBusy, 0, 1))
        return;

    uint32_t step = frames >> 8;
    if (step < 1)
        step = 1;

    uint32_t sampleIndex = 0;
    for (uint32_t index = 0; index != 256; index++)
    {
        uint32_t clampedIndex = sampleIndex;
        if (clampedIndex > frames - 1)
            clampedIndex = frames - 1;
        uint32_t offset = clampedIndex * channels;
        int16_t value = samples[offset];
        if (channels != 1)
        {
            int16_t second = samples[offset + 1];
            value = (int16_t)(((int)value + (int)second) / 2);
        }
        OGPluginMusicSpectrumSamples[index] = value;
        sampleIndex += step;
    }

    dispatch_async(OGPluginMusicSpectrumQueue, ^
    {
        OGPluginMusicSpectrumAnalyze();
    });
}

bool OGPluginMusicSpectrumCopyBands(float *bands, uint32_t count)
{
    if (bands == NULL || count < 16)
        return false;

    bool result = false;
    pthread_mutex_lock(&OGPluginMusicSpectrumBandsLock);
    if (OGPluginMusicSpectrumActive != 0 && CACurrentMediaTime() - OGPluginMusicSpectrumBandsTime < 0.6)
    {
        memcpy(bands, OGPluginMusicSpectrumBands, 16 * sizeof(float));
        result = true;
    }
    else
    {
        memset(bands, 0, 16 * sizeof(float));
    }
    pthread_mutex_unlock(&OGPluginMusicSpectrumBandsLock);
    return result;
}

#endif
