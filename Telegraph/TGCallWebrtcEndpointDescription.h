#import <Foundation/Foundation.h>

@interface TGCallWebrtcEndpointDescription : NSObject

@property (nonatomic, readonly) int64_t identifier;
@property (nonatomic, readonly) int32_t flags;
@property (nonatomic, readonly) bool turn;
@property (nonatomic, readonly) bool stun;
@property (nonatomic, strong, readonly) NSString *ipv4;
@property (nonatomic, strong, readonly) NSString *ipv6;
@property (nonatomic, readonly) int32_t port;
@property (nonatomic, strong, readonly) NSString *username;
@property (nonatomic, strong, readonly) NSString *password;

- (instancetype)initWithIdentifier:(int64_t)identifier flags:(int32_t)flags ipv4:(NSString *)ipv4 ipv6:(NSString *)ipv6 port:(int32_t)port username:(NSString *)username password:(NSString *)password;

@end
