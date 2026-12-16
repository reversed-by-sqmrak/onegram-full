#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginMediaCapture : NSObject

+ (id)captureDescription:(NSDictionary *)description options:(NSDictionary *)options completion:(void (^)(NSString *path))completion;
+ (id)captureView:(UIView *)view options:(NSDictionary *)options completion:(void (^)(NSString *path))completion;
+ (BOOL)saveToPhotos:(NSString *)path completion:(void (^)(NSString *error))completion;

@end

#endif
