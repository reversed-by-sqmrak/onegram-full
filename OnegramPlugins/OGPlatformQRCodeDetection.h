#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>
#import "../thirdparty/quirc/quirc.h"

@interface OGPlatformQRCodeDetection : NSObject

@property (nonatomic, readonly) NSString *payload;
@property (nonatomic, readonly) CGPoint topLeft;
@property (nonatomic, readonly) CGPoint topRight;
@property (nonatomic, readonly) CGPoint bottomRight;
@property (nonatomic, readonly) CGPoint bottomLeft;

- (instancetype)initWithPayload:(NSString *)payload corners:(const struct quirc_point *)corners;

@end

#endif
