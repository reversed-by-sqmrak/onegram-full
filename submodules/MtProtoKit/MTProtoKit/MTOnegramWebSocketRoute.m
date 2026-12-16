
#import "MTOnegramWebSocketRoute.h"

@implementation MTOnegramWebSocketRoute

- (instancetype)initWithDomain:(NSString *)domain target:(NSString *)target
{
    return [self initWithDomain:domain target:target serverName:nil secure:YES];
}

- (instancetype)initWithDomain:(NSString *)domain target:(NSString *)target serverName:(NSString *)serverName secure:(bool)secure
{
    self = [super init];
    if (self != nil)
    {
        _domain = domain;
        _target = target;
        _serverName = serverName;
        _secure = secure;
        _port = secure ? 443 : 80;
        _endpoint = [NSString stringWithFormat:@"%@:%d", target, (int)_port];

        NSMutableString *key = [NSMutableString stringWithFormat:@"%@|%@", domain, target];
        if (serverName != nil)
            [key appendFormat:@"|%@", serverName];
        if (!secure)
            [key appendString:@"|plain"];
        _key = key;
    }
    return self;
}

- (MTOnegramWebSocketRoute *)frontedRoute
{
    return [[MTOnegramWebSocketRoute alloc] initWithDomain:_domain target:_target serverName:@"sprinthost.ru" secure:YES];
}

- (MTOnegramWebSocketRoute *)plainRoute
{
    return [[MTOnegramWebSocketRoute alloc] initWithDomain:_domain target:_target serverName:nil secure:NO];
}

@end
