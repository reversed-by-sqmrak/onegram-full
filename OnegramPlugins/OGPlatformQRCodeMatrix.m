#import "OGPlatformQRCodeMatrix.h"

#if OG_PLUGINS_AVAILABLE

@implementation OGPlatformQRCodeMatrix
{
    NSData *_modules;
}

- (instancetype)initWithSize:(int)size modules:(NSData *)modules
{
    self = [super init];
    if (self != nil)
    {
        _size = size;
        _modules = modules;
    }
    return self;
}

- (bool)isDarkAtX:(int)x y:(int)y
{
    if (x < 0 || y < 0 || x >= _size || y >= _size)
        return false;
    const uint8_t *bytes = _modules.bytes;
    if (bytes == NULL)
        return false;
    return bytes[y * _size + x] != 0;
}

@end

#endif
