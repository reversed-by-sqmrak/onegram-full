#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>
#import "../submodules/MtProtoKit/MTProtoKit/MTRequestInterceptor.h"

@interface OGPluginRequestInterceptor : NSObject <MTRequestInterceptor>

@property (nonatomic, readonly) int account;

- (instancetype)initWithAccount:(int)account;

@end

#endif
