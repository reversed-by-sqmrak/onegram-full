#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>
#include <stdint.h>
#include <stddef.h>

@interface OGPlatformQRCodeDetector : NSObject

- (void)dealloc;
- (uint8_t *)beginWithWidth:(int)width height:(int)height;
- (NSArray *)decodeCurrentBuffer;
- (NSArray *)detectInGrayscalePixels:(const uint8_t *)pixels width:(int)width height:(int)height bytesPerRow:(size_t)bytesPerRow;

@end

#endif
