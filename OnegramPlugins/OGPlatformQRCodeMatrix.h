#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGPlatformQRCodeMatrix : NSObject

@property (nonatomic, readonly) int size;

- (instancetype)initWithSize:(int)size modules:(NSData *)modules;
- (bool)isDarkAtX:(int)x y:(int)y;

@end

#endif
