#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@class AVPlayerItem;

#ifdef __cplusplus
extern "C" {
#endif

FOUNDATION_EXPORT void OGPluginMusicAudioTapAttach(AVPlayerItem *item);

#ifdef __cplusplus
}
#endif

#endif
