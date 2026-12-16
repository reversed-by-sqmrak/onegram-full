
#import "MTOnegramWebSocketGateState.h"

@implementation MTOnegramWebSocketGateState

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        _waiting = [[NSMutableArray alloc] init];
        _running = [[NSMutableArray alloc] init];
        _starts = [[NSMutableArray alloc] init];
        _stalls = [[NSMutableDictionary alloc] init];
        _pausedUntil = [[NSMutableDictionary alloc] init];
    }
    return self;
}

- (double)pausedUntilForServerName:(NSString *)serverName
{
    return [[_pausedUntil objectForKeyedSubscript:serverName] doubleValue];
}

@end
