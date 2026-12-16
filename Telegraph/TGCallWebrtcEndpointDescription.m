#import "TGCallWebrtcEndpointDescription.h"

@interface TGCallWebrtcEndpointDescription ()

@property (nonatomic) int64_t identifier;
@property (nonatomic) int32_t flags;
@property (nonatomic) bool turn;
@property (nonatomic) bool stun;
@property (nonatomic, strong) NSString *ipv4;
@property (nonatomic, strong) NSString *ipv6;
@property (nonatomic) int32_t port;
@property (nonatomic, strong) NSString *username;
@property (nonatomic, strong) NSString *password;

@end

@implementation TGCallWebrtcEndpointDescription

- (instancetype)initWithIdentifier:(int64_t)identifier flags:(int32_t)flags ipv4:(NSString *)ipv4 ipv6:(NSString *)ipv6 port:(int32_t)port username:(NSString *)username password:(NSString *)password
{
    self = [super init];
    if (self != nil)
    {
        _identifier = identifier;
        _flags = flags;
        _stun = (flags & 2) != 0;
        _turn = (flags & 1) != 0;
        _ipv4 = ipv4 != nil ? ipv4 : @"";
        _ipv6 = ipv6 != nil ? ipv6 : @"";
        _port = port;
        _username = username != nil ? username : @"";
        _password = password != nil ? password : @"";
    }
    return self;
}

@end
