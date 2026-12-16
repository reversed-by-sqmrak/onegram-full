#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@class SQueue;

@interface OGMusicTrackHandoff : NSObject

- (instancetype)initWithQueue:(SQueue *)queue;
- (void)noteRemainingPlaybackTime:(double)time;
- (void)holdIfInBackground;
- (void)finish;

@end

#endif
