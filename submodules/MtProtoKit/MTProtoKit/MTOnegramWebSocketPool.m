
#import "MTOnegramWebSocketPool.h"

#import "MTOnegramWebSocketAttempt.h"
#import "MTOnegramWebSocketInternal.h"
#import "MTOnegramWebSocketPoolDemand.h"
#import "MTOnegramWebSocketPoolEntry.h"
#import "MTOnegramWebSocketRoute.h"
#import "MTOnegramWebSocketRouteRecord.h"

#import "GCDAsyncSocket.h"
#import "MTQueue.h"
#import "MTTcpConnection.h"

@interface MTOnegramWebSocketPool () <MTOnegramWebSocketAttemptDelegate>
{
    NSMutableDictionary *_entries;
    NSMutableDictionary *_attempts;
    NSMutableDictionary *_demands;
}

@end

static NSMutableDictionary *MTOnegramWebSocketRouteRecords(void)
{
    static NSMutableDictionary *records = nil;
    if (records == nil)
        records = [[NSMutableDictionary alloc] init];
    return records;
}

static MTOnegramWebSocketRouteRecord *MTOnegramWebSocketRouteRecordForRoute(MTOnegramWebSocketRoute *route)
{
    NSMutableDictionary *records = MTOnegramWebSocketRouteRecords();
    MTOnegramWebSocketRouteRecord *record = records[route.key];
    if (record == nil)
    {
        record = [[MTOnegramWebSocketRouteRecord alloc] init];
        records[route.key] = record;
    }
    return record;
}

NSArray *MTOnegramWebSocketCandidates(NSArray *candidates)
{
    NSMutableDictionary *records = MTOnegramWebSocketRouteRecords();
    double now = CFAbsoluteTimeGetCurrent();
    double tlsRetryTime = MTOnegramWebSocketTLSRetryTime;

    NSMutableArray *latencyRoutes = [[NSMutableArray alloc] init];
    NSMutableArray *preferredRoutes = [[NSMutableArray alloc] init];
    NSMutableArray *fallbackRoutes = [[NSMutableArray alloc] init];
    NSMutableArray *blockedRoutes = [[NSMutableArray alloc] init];
    NSMutableDictionary *unblockTimes = [[NSMutableDictionary alloc] init];

    for (MTOnegramWebSocketRoute *route in candidates)
    {
        MTOnegramWebSocketRouteRecord *record = records[route.key];
        double endpointPause = [MTOnegramWebSocketEndpointPauses()[route.endpoint] doubleValue];
        double availableAt = MAX(record.blockedUntil, endpointPause);

        if (availableAt > now)
        {
            [blockedRoutes addObject:route];
            unblockTimes[route.key] = @(availableAt);
            continue;
        }

        if (record.latency > 0.0)
        {
            [latencyRoutes addObject:route];
            continue;
        }

        if (tlsRetryTime <= now)
        {
            if (route.secure)
            {
                [preferredRoutes addObject:route];
                continue;
            }
        }
        else
        {
            if (!route.secure)
            {
                [preferredRoutes addObject:route];
                continue;
            }
        }

        [fallbackRoutes addObject:route];
    }

    [latencyRoutes sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(MTOnegramWebSocketRoute *route1, MTOnegramWebSocketRoute *route2)
    {
        double latency1 = ((MTOnegramWebSocketRouteRecord *)records[route1.key]).latency;
        double latency2 = ((MTOnegramWebSocketRouteRecord *)records[route2.key]).latency;
        if (latency1 < latency2)
            return NSOrderedAscending;
        if (latency1 > latency2)
            return NSOrderedDescending;
        return NSOrderedSame;
    }];

    [blockedRoutes sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(MTOnegramWebSocketRoute *route1, MTOnegramWebSocketRoute *route2)
    {
        double time1 = [unblockTimes[route1.key] doubleValue];
        double time2 = [unblockTimes[route2.key] doubleValue];
        if (time1 < time2)
            return NSOrderedAscending;
        if (time1 > time2)
            return NSOrderedDescending;
        return NSOrderedSame;
    }];

    [latencyRoutes addObjectsFromArray:preferredRoutes];
    [latencyRoutes addObjectsFromArray:fallbackRoutes];
    [latencyRoutes addObjectsFromArray:blockedRoutes];

    return latencyRoutes;
}

void MTOnegramWebSocketUpdateRouteLatency(MTOnegramWebSocketRoute *route, double latency)
{
    MTOnegramWebSocketRouteRecord *record = MTOnegramWebSocketRouteRecordForRoute(route);
    if (record.latency > 0.0)
        latency = latency * 0.3 + record.latency * 0.7;
    record.latency = latency;
    record.failures = 0;
    record.blockedUntil = 0.0;
}

void MTOnegramWebSocketRecordRouteFailure(MTOnegramWebSocketRoute *route, bool rejected)
{
    MTOnegramWebSocketRouteRecord *record = MTOnegramWebSocketRouteRecordForRoute(route);
    record.failures += 1;

    NSTimeInterval delay = 30.0;
    for (unsigned int index = 1; index < record.failures && delay < 600.0; index++)
        delay *= 2.0;
    if (delay > 600.0)
        delay = 600.0;

    if (rejected && delay < 1800.0)
        delay = 1800.0;

    record.blockedUntil = CFAbsoluteTimeGetCurrent() + delay;
}

@implementation MTOnegramWebSocketPool

+ (MTOnegramWebSocketPool *)sharedPool
{
    static MTOnegramWebSocketPool *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        instance = [[MTOnegramWebSocketPool alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        _entries = [[NSMutableDictionary alloc] init];
        _attempts = [[NSMutableDictionary alloc] init];
        _demands = [[NSMutableDictionary alloc] init];
    }
    return self;
}

- (NSMutableArray *)entriesForKey:(NSString *)key
{
    NSMutableArray *entries = _entries[key];
    if (entries == nil)
    {
        entries = [[NSMutableArray alloc] init];
        _entries[key] = entries;
    }
    return entries;
}

- (NSMutableArray *)attemptsForKey:(NSString *)key
{
    NSMutableArray *attempts = _attempts[key];
    if (attempts == nil)
    {
        attempts = [[NSMutableArray alloc] init];
        _attempts[key] = attempts;
    }
    return attempts;
}

- (void)discardEntry:(MTOnegramWebSocketPoolEntry *)entry
{
    [[self entriesForKey:entry.key] removeObject:entry];

    GCDAsyncSocket *socket = entry.socket;
    [socket setDelegate:nil];
    [socket disconnect];
    entry.socket = nil;
}

- (void)entryDisconnected:(MTOnegramWebSocketPoolEntry *)entry
{
    [self discardEntry:entry];
}

- (bool)demandIsRecentForKey:(NSString *)key
{
    MTOnegramWebSocketPoolDemand *demand = _demands[key];
    if (demand == nil)
        return false;
    return CFAbsoluteTimeGetCurrent() - demand.lastDemand < 120.0;
}

- (void)refillKey:(NSString *)key
{
    MTOnegramWebSocketPoolDemand *demand = _demands[key];
    if (demand == nil || ![self demandIsRecentForKey:key])
        return;

    NSMutableArray *attempts = [self attemptsForKey:key];
    NSArray *candidates = MTOnegramWebSocketCandidates(demand.candidates);
    if (candidates.count == 0)
        return;

    while (true)
    {
        NSMutableArray *entries = [self entriesForKey:key];
        if (entries.count + attempts.count > 1)
            break;

        MTOnegramWebSocketRoute *route = candidates[0];
        MTOnegramWebSocketAttempt *attempt = [[MTOnegramWebSocketAttempt alloc] initWithRoute:route path:demand.path interface:demand.interface verificationTime:demand.verificationTime usageCalculationInfo:nil];
        attempt.delegate = self;
        attempt.poolKey = key;
        [attempts addObject:attempt];
        [attempt start];
    }
}

- (void)noteDemandForKey:(NSString *)key candidates:(NSArray *)candidates path:(NSString *)path interface:(NSString *)interface verificationTime:(double)verificationTime
{
    MTOnegramWebSocketPoolDemand *demand = _demands[key];
    if (demand == nil)
    {
        demand = [[MTOnegramWebSocketPoolDemand alloc] init];
        _demands[key] = demand;
    }

    demand.candidates = candidates;
    demand.path = path;
    demand.interface = interface;
    demand.verificationTime = verificationTime;
    demand.lastDemand = CFAbsoluteTimeGetCurrent();
    [self refillKey:key];
}

- (GCDAsyncSocket *)takeSocketForKey:(NSString *)key route:(MTOnegramWebSocketRoute **)route
{
    NSMutableArray *entries = [self entriesForKey:key];
    double now = CFAbsoluteTimeGetCurrent();

    while (entries.count != 0)
    {
        MTOnegramWebSocketPoolEntry *entry = [entries lastObject];
        [entries removeLastObject];

        GCDAsyncSocket *socket = entry.socket;
        entry.socket = nil;

        if (now - entry.createdAt >= 45.0 || socket == nil || socket.isDisconnected)
        {
            [socket setDelegate:nil];
            [socket disconnect];
            continue;
        }

        [socket synchronouslySetDelegate:nil delegateQueue:[[MTTcpConnection tcpQueue] nativeQueue]];
        if (route != NULL)
            *route = entry.route;
        return socket;
    }

    return nil;
}

- (void)storeSocket:(GCDAsyncSocket *)socket route:(MTOnegramWebSocketRoute *)route key:(NSString *)key
{
    if (socket == nil)
        return;

    NSMutableArray *entries = [self entriesForKey:key];
    if (entries.count >= 2)
    {
        [socket setDelegate:nil];
        [socket disconnect];
        return;
    }

    MTOnegramWebSocketPoolEntry *entry = [[MTOnegramWebSocketPoolEntry alloc] init];
    entry.socket = socket;
    entry.route = route;
    entry.key = key;
    entry.createdAt = CFAbsoluteTimeGetCurrent();

    [socket setUsageCalculationInfo:nil];
    [socket synchronouslySetDelegate:entry delegateQueue:[[MTTcpConnection tcpQueue] nativeQueue]];
    [entries addObject:entry];

    __weak MTOnegramWebSocketPoolEntry *weakEntry = entry;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(45.0 * NSEC_PER_SEC)), [[MTTcpConnection tcpQueue] nativeQueue], ^
    {
        MTOnegramWebSocketPoolEntry *strongEntry = weakEntry;
        if (strongEntry != nil && strongEntry.socket != nil)
        {
            [self discardEntry:strongEntry];
            [self refillKey:key];
        }
    });
}

- (void)adoptAttempt:(MTOnegramWebSocketAttempt *)attempt key:(NSString *)key
{
    NSMutableArray *attempts = [self attemptsForKey:key];
    NSMutableArray *entries = [self entriesForKey:key];
    if (entries.count + attempts.count < 2)
    {
        attempt.delegate = self;
        attempt.poolKey = key;
        [attempts addObject:attempt];
    }
    else
    {
        [attempt cancel];
    }
}

- (void)onegramWebSocketAttemptOpened:(MTOnegramWebSocketAttempt *)attempt
{
    [[self attemptsForKey:attempt.poolKey] removeObject:attempt];
    MTOnegramWebSocketUpdateRouteLatency(attempt.route, attempt.latency);
    [self storeSocket:[attempt detachSocket] route:attempt.route key:attempt.poolKey];
}

- (void)onegramWebSocketAttemptFailed:(MTOnegramWebSocketAttempt *)attempt
{
    [[self attemptsForKey:attempt.poolKey] removeObject:attempt];
    if (!attempt.skipped)
        MTOnegramWebSocketRecordRouteFailure(attempt.route, attempt.rejected);
}

@end
