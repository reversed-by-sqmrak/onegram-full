#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@class TGAnimatedStickerFrames;

@interface OGPluginCompatLottie : NSObject

+ (NSString *)validatedPath:(NSString *)path width:(int)width height:(int)height;
+ (TGAnimatedStickerFrames *)framesForPath:(NSString *)path width:(int)width height:(int)height;
+ (NSDictionary *)infoForPath:(NSString *)path width:(int)width height:(int)height;
+ (NSData *)frameForPath:(NSString *)path width:(int)width height:(int)height index:(int)index;

@end

#endif
