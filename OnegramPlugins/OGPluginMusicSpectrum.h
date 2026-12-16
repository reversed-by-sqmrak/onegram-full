#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

FOUNDATION_EXPORT void OGPluginMusicSpectrumSetActive(bool active);
FOUNDATION_EXPORT void OGPluginMusicSpectrumSubmitPCM(const int16_t *samples, uint32_t frames, uint32_t channels);
FOUNDATION_EXPORT bool OGPluginMusicSpectrumCopyBands(float *bands, uint32_t count);

#ifdef __cplusplus
}
#endif

#endif
