#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGPluginSDKService : NSObject

+ (void)invalidate;
+ (void)configure:(id)configuration;
+ (void)updatePeer:(int64_t)peerId message:(int)messageId description:(id)description version:(id)version;

@end

#endif
