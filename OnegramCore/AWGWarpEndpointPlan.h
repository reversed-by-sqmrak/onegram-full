#import <Foundation/Foundation.h>

@class AWGConfig;

@interface AWGWarpEndpointPlan : NSObject

- (instancetype)initWithConfig:(AWGConfig *)config;
- (void)dealloc;
- (void)queueAroundEndpoint:(NSString *)endpoint startingWithIt:(BOOL)startingWithIt;
- (NSString *)nextEndpoint;
- (int)upcomingTransport;
- (int)prepareConfig:(AWGConfig *)config;
- (void)noteWorkingConfig:(AWGConfig *)config;
- (void)noteFailedConfig:(AWGConfig *)config;
- (void)skipUnavailableTransport;

@end
