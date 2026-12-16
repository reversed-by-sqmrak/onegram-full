
#import "MTOnegramWebSocketHandshakeGate.h"

#import "MTLogging.h"
#import "MTQueue.h"
#import "MTTcpConnection.h"
#import "MTOnegramWebSocketAttempt.h"
#import "MTOnegramWebSocketGateState.h"
#import "MTOnegramWebSocketRoute.h"

@interface MTOnegramWebSocketHandshakeGate ()
{
    NSMutableDictionary *_states;
}

@end

static void MTOnegramWebSocketTrimTimestamps(NSMutableArray *timestamps, double cutoff)
{
    while (timestamps.count != 0)
    {
        NSNumber *value = [timestamps objectAtIndexedSubscript:0];
        if ([value doubleValue] > cutoff)
            break;
        [timestamps removeObjectAtIndex:0];
    }
}

@implementation MTOnegramWebSocketHandshakeGate

+ (MTOnegramWebSocketHandshakeGate *)sharedGate
{
    static MTOnegramWebSocketHandshakeGate *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        instance = [[MTOnegramWebSocketHandshakeGate alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        _states = [[NSMutableDictionary alloc] init];
    }
    return self;
}

- (MTOnegramWebSocketGateState *)stateForServer:(NSString *)serverName
{
    MTOnegramWebSocketGateState *state = _states[serverName];
    if (state == nil)
    {
        state = [[MTOnegramWebSocketGateState alloc] init];
        _states[serverName] = state;
    }
    return state;
}

- (void)enqueueAttempt:(MTOnegramWebSocketAttempt *)attempt
{
    NSString *target = attempt.route.target;
    MTOnegramWebSocketGateState *state = [self stateForServer:target];
    [state.waiting addObject:attempt];
    [self pumpServer:target];
}

- (void)attemptFinished:(MTOnegramWebSocketAttempt *)attempt stalled:(bool)stalled succeeded:(bool)succeeded
{
    NSString *target = attempt.route.target;
    MTOnegramWebSocketGateState *state = _states[target];
    if (state == nil)
        return;

    bool wasRunning = [state.running containsObject:attempt];
    [state.waiting removeObject:attempt];
    [state.running removeObject:attempt];

    if (wasRunning)
    {
        NSString *serverName = attempt.serverName;
        double now = CFAbsoluteTimeGetCurrent();

        if (succeeded)
        {
            [state.stalls removeObjectForKey:serverName];
        }
        else if (stalled)
        {
            NSMutableArray *stalls = state.stalls[serverName];
            if (stalls == nil)
            {
                stalls = [[NSMutableArray alloc] init];
                state.stalls[serverName] = stalls;
            }
            [stalls addObject:@(now)];
            MTOnegramWebSocketTrimTimestamps(stalls, now - 30.0);

            if (stalls.count >= 2)
            {
                if ([state pausedUntilForServerName:serverName] <= now)
                {
                    state.pausedUntil[serverName] = @(now + 120.0);
                    [state.stalls removeObjectForKey:serverName];

                    if (MTLogEnabled() == 1)
                        MTLog(@"WSTRACE gate server=%@ sni=%@ stage=pause seconds=%.0f waiting=%lu", target, serverName, 120.0, (unsigned long)state.waiting.count);
                }
            }
        }
    }

    [self pumpServer:target];
}

- (void)dropWaitingAttemptsForServer:(NSString *)serverName
{
    MTOnegramWebSocketGateState *state = _states[serverName];
    if (state.waiting.count == 0)
        return;

    NSArray *waiting = [state.waiting copy];
    [state.waiting removeAllObjects];
    for (MTOnegramWebSocketAttempt *attempt in waiting)
        [attempt skipUnreachableEndpoint];
}

- (MTOnegramWebSocketAttempt *)nextAttemptInState:(MTOnegramWebSocketGateState *)state now:(double)now
{
    for (MTOnegramWebSocketAttempt *attempt in state.waiting)
    {
        if ([state pausedUntilForServerName:attempt.serverName] <= now)
            return attempt;
    }
    return nil;
}

- (void)pumpServer:(NSString *)serverName
{
    MTOnegramWebSocketGateState *state = _states[serverName];
    if (state == nil)
        return;

    double now = CFAbsoluteTimeGetCurrent();
    MTOnegramWebSocketTrimTimestamps(state.starts, now - 20.0);

    if (state.running.count <= 1)
    {
        while (state.starts.count <= 5)
        {
            MTOnegramWebSocketAttempt *attempt = [self nextAttemptInState:state now:now];
            if (attempt == nil)
                break;

            [state.waiting removeObject:attempt];
            [state.running addObject:attempt];
            [state.starts addObject:@(now)];
            [attempt begin];

            if (state.running.count >= 2)
                break;
        }
    }

    if (state.waiting.count == 0 || state.pumpScheduled)
        return;
    if (state.running.count > 1)
        return;

    double delay = 0.0;
    if (state.starts.count < 6)
    {
        for (MTOnegramWebSocketAttempt *attempt in state.waiting)
        {
            double pausedUntil = [state pausedUntilForServerName:attempt.serverName];
            if (pausedUntil < delay || delay == 0.0)
                delay = pausedUntil;
        }
    }
    else
    {
        delay = [state.starts[0] doubleValue] + 20.0;
    }

    if (delay <= now)
        return;

    state.pumpScheduled = YES;
    __weak MTOnegramWebSocketHandshakeGate *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((delay - now) * 1000000000.0)), [[MTTcpConnection tcpQueue] nativeQueue], ^
    {
        MTOnegramWebSocketHandshakeGate *strongSelf = weakSelf;
        [state setPumpScheduled:NO];
        [strongSelf pumpServer:serverName];
    });
}

@end
