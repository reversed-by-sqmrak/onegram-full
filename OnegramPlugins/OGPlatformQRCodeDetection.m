#import "OGPlatformQRCodeDetection.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>
#import "../thirdparty/quirc/quirc.h"

@implementation OGPlatformQRCodeDetection

- (instancetype)initWithPayload:(NSString *)payload corners:(const struct quirc_point *)corners
{
    self = [super init];
    if (self != nil)
    {
        _payload = payload;
        _topLeft = CGPointMake((CGFloat)corners[0].x, (CGFloat)corners[0].y);
        _topRight = CGPointMake((CGFloat)corners[1].x, (CGFloat)corners[1].y);
        _bottomRight = CGPointMake((CGFloat)corners[2].x, (CGFloat)corners[2].y);
        _bottomLeft = CGPointMake((CGFloat)corners[3].x, (CGFloat)corners[3].y);
    }
    return self;
}

@end

#endif
