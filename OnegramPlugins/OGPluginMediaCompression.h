#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGPluginMediaCompression : NSObject

+ (id)compressVideo:(NSString *)path options:(NSDictionary *)options completion:(void (^)(NSString *path, NSString *error))completion;

@end

#endif
