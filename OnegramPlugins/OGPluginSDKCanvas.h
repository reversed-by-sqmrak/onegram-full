#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginSDKCanvas : NSObject

+ (id)presentTemplateWithDescription:(id)description;
+ (id)jpegFromImageData:(id)data;
+ (id)presentWithDescription:(id)description;

@end

#endif
