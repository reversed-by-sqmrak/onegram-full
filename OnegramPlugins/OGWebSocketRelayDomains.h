#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGWebSocketRelayDomains : NSObject

+ (OGWebSocketRelayDomains *)shared;

- (instancetype)init;
- (void)dealloc;
- (NSArray *)domains;
- (void)refreshIfStale;
- (void)refreshOnQueue;

@end

#endif
