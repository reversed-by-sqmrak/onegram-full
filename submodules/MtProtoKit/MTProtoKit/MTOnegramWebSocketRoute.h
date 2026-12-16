
#import <Foundation/Foundation.h>

@interface MTOnegramWebSocketRoute : NSObject

@property (nonatomic, strong, readonly) NSString *domain;
@property (nonatomic, strong, readonly) NSString *target;
@property (nonatomic, strong, readonly) NSString *serverName;
@property (nonatomic, readonly) bool secure;
@property (nonatomic, readonly) uint16_t port;
@property (nonatomic, strong, readonly) NSString *endpoint;
@property (nonatomic, strong, readonly) NSString *key;

- (instancetype)initWithDomain:(NSString *)domain target:(NSString *)target;
- (instancetype)initWithDomain:(NSString *)domain target:(NSString *)target serverName:(NSString *)serverName secure:(bool)secure;

- (MTOnegramWebSocketRoute *)frontedRoute;
- (MTOnegramWebSocketRoute *)plainRoute;

@end
