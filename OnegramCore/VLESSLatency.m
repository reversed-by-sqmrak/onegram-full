#import "VLESSLatency.h"
#import "VLLatencyState.h"
#import "VLESSConfig.h"
#import "VLESSSession.h"
#import "OGCoreSupport.h"
#import "OGCoreSocket.h"
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <netdb.h>
#include <poll.h>
#include <sys/socket.h>
#include <sys/sysctl.h>
#include <sys/types.h>
#include <unistd.h>
#include <time.h>

NSString * const VLESSLatencyDidChangeNotification = @"VLESSLatencyDidChangeNotification";

static const NSTimeInterval kVLESSLatencyConnectTimeout = 3.0;
static const NSTimeInterval kVLESSLatencyProbeTimeout = 20.0;

static unsigned int VLESSLatencyNetworkGeneration(void) {
    struct ifaddrs *interfaces = NULL;
    uint32_t hash = 2166136261u;
    if (getifaddrs(&interfaces) == 0) {
        for (struct ifaddrs *item = interfaces; item; item = item->ifa_next) {
            if (!item->ifa_addr || !(item->ifa_flags & IFF_UP) || (item->ifa_flags & IFF_LOOPBACK)) continue;
            if (item->ifa_addr->sa_family != AF_INET && item->ifa_addr->sa_family != AF_INET6) continue;
            if (item->ifa_name) {
                for (const char *p = item->ifa_name; *p; p++) hash = (hash ^ (uint8_t)*p) * 16777619u;
            }
            hash = (hash ^ (uint32_t)item->ifa_flags) * 16777619u;
            if (item->ifa_addr->sa_family == AF_INET) {
                const struct sockaddr_in *address = (const struct sockaddr_in *)item->ifa_addr;
                const uint8_t *bytes = (const uint8_t *)&address->sin_addr.s_addr;
                for (size_t i = 0; i < sizeof(address->sin_addr.s_addr); i++) hash = (hash ^ bytes[i]) * 16777619u;
            } else if (item->ifa_addr->sa_family == AF_INET6) {
                const struct sockaddr_in6 *address = (const struct sockaddr_in6 *)item->ifa_addr;
                const uint8_t *bytes = (const uint8_t *)&address->sin6_addr;
                for (size_t i = 0; i < sizeof(address->sin6_addr); i++) hash = (hash ^ bytes[i]) * 16777619u;
            }
        }
        freeifaddrs(interfaces);
    }
    return hash;
}

static BOOL VLESSLatencyConnect(NSString *host, uint16_t port, NSTimeInterval timeout,
                                int *failureCode, int *latencyMillis) {
    if (latencyMillis) *latencyMillis = -1;
    if (failureCode) *failureCode = 0;
    if (host.length == 0) {
        if (failureCode) *failureCode = 1;
        return NO;
    }
    struct addrinfo hints;
    struct addrinfo *addresses = NULL;
    char portText[8];
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    snprintf(portText, sizeof(portText), "%u", (unsigned)port);
    int result = getaddrinfo([host UTF8String], portText, &hints, &addresses);
    if (result != 0 || !addresses) {
        if (failureCode) *failureCode = 1;
        return NO;
    }
    BOOL connected = NO;
    int savedFailure = 2;
    for (struct addrinfo *address = addresses; address && !connected; address = address->ai_next) {
        int fd = socket(address->ai_family, address->ai_socktype, address->ai_protocol);
        if (fd < 0) continue;
        if (OGCoreSocketPrepare(fd) < 0) { close(fd); continue; }
        int flags = fcntl(fd, F_GETFL, 0);
        if (flags < 0 || fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0) { close(fd); continue; }
        NSTimeInterval started = [NSDate timeIntervalSinceReferenceDate];
        int rc = connect(fd, address->ai_addr, address->ai_addrlen);
        if (rc == 0) {
            connected = YES;
        } else if (errno == EINPROGRESS) {
            struct pollfd descriptor;
            descriptor.fd = fd;
            descriptor.events = POLLOUT;
            descriptor.revents = 0;
            int milliseconds = (int)(timeout * 1000.0);
            if (milliseconds <= 0) milliseconds = 1;
            int ready = poll(&descriptor, 1, milliseconds);
            if (ready > 0) {
                int socketError = 0;
                socklen_t length = sizeof(socketError);
                if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &socketError, &length) == 0 && socketError == 0) {
                    connected = YES;
                }
            } else if (ready == 0) {
                savedFailure = 3;
            }
        }
        if (connected) {
            if (latencyMillis) {
                int elapsed = (int)(([NSDate timeIntervalSinceReferenceDate] - started) * 1000.0);
                if (elapsed < 0) elapsed = 0;
                *latencyMillis = elapsed;
            }
            close(fd);
            break;
        }
        close(fd);
    }
    freeaddrinfo(addresses);
    if (!connected) {
        if (failureCode) *failureCode = savedFailure;
        return NO;
    }
    return YES;
}

static NSString *VLESSLatencyConnectFailureDescription(int failureCode) {
    switch (failureCode) {
        case 1: return @"Не удалось разрешить имя сервера";
        case 3: return @"Сервер не ответил вовремя";
        default: return @"Не удалось подключиться к серверу";
    }
}

static int VLESSLatencyEcho(NSString *host) {
    int latency = -1;
    if (!VLESSLatencyConnect(host, 443, kVLESSLatencyConnectTimeout, NULL, &latency)) return -1;
    return latency;
}

typedef struct {
    int values[5];
    unsigned int count;
    unsigned int next;
} VLESSLatencySamples;

static int VLESSLatencyAddSample(void *rawSamples, int value) {
    VLESSLatencySamples *samples = (VLESSLatencySamples *)rawSamples;
    samples->values[samples->next] = value;
    samples->next = (samples->next + 1) % 5;
    if (samples->count <= 4) samples->count++;
    int sorted[5];
    memcpy(sorted, samples->values, 4 * samples->count);
    for (unsigned int i = 1; i < samples->count; i++) {
        int item = sorted[i];
        int j = (int)i - 1;
        while (j >= 0 && sorted[j] > item) {
            sorted[j + 1] = sorted[j];
            j--;
        }
        sorted[j + 1] = item;
    }
    unsigned int middle = samples->count >> 1;
    if (samples->count & 1) return sorted[middle];
    return (sorted[middle] + sorted[middle - 1] + 1) / 2;
}

static unsigned int VLESSLatencyWorkerLimit(void) {
    static unsigned int limit;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        int cpus = 0;
        size_t size = sizeof(cpus);
        if (sysctlbyname("hw.ncpu", &cpus, &size, NULL, 0) != 0 || cpus <= 0) cpus = 1;
        limit = cpus > 1 ? 6 : 2;
    });
    return limit;
}

@implementation VLESSLatency {
    NSMutableDictionary *_states;
    NSMutableArray *_queue;
    NSMutableSet *_queuedLines;
    NSMutableSet *_running;
    BOOL _changePending;
    unsigned int _workers;
    unsigned long _generation;
}

+ (VLESSLatency *)shared {
    static VLESSLatency *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        instance = [[VLESSLatency alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _states = [[NSMutableDictionary alloc] init];
        _queue = [[NSMutableArray alloc] init];
        _queuedLines = [[NSMutableSet alloc] init];
        _running = [[NSMutableSet alloc] init];
    }
    return self;
}

- (void)dealloc {
    [_states release];
    [_queue release];
    [_queuedLines release];
    [_running release];
    [super dealloc];
}

- (void)postChange {
    @synchronized (self) {
        if (_changePending) return;
        _changePending = YES;
    }
    dispatch_time_t when = dispatch_time(DISPATCH_TIME_NOW, 250000000LL);
    dispatch_after(when, dispatch_get_main_queue(), ^{
        @synchronized (self) {
            _changePending = NO;
        }
        [[NSNotificationCenter defaultCenter] postNotificationName:VLESSLatencyDidChangeNotification object:self];
    });
}

- (VLLatencyState *)stateForLine:(NSString *)line {
    VLLatencyState *state = [_states objectForKey:line];
    if (!state) {
        state = [[[VLLatencyState alloc] init] autorelease];
        VLESSConfig *config = [VLESSConfig configFromURI:line];
        state->config = [config retain];
        state->unsupported = ![config isSupported];
        state->datagram = [config protocol] == 7 || [config protocol] == 6;
        state->pingMs = -1;
        state->checkMs = -1;
        [_states setObject:state forKey:line];
    }
    return state;
}

- (void)updateLines:(NSArray *)lines checkedLines:(NSArray *)checkedLines {
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    unsigned long generation = (unsigned long)VLESSLatencyNetworkGeneration();
    BOOL changed = NO;
    unsigned int spawn = 0;
    @synchronized (self) {
        if (generation != _generation) {
            _generation = generation;
            for (VLLatencyState *state in [_states allValues]) [state forgetMeasurements];
            changed = YES;
        }
        NSSet *checked = checkedLines ? [NSSet setWithArray:checkedLines] : [NSSet set];
        NSMutableArray *jobs = [NSMutableArray array];
        NSMutableSet *queued = [NSMutableSet set];
        NSArray *lineList = [lines isKindOfClass:[NSArray class]] ? lines : [NSArray array];
        for (id candidate in lineList) {
            if (![candidate isKindOfClass:[NSString class]] || [queued containsObject:candidate] ||
                [_running containsObject:candidate]) continue;
            VLLatencyState *state = [self stateForLine:candidate];
            if (state->unsupported) continue;
            int job = [state dueJobAt:now allowCheck:[checked containsObject:candidate]];
            if (job == -1) continue;
            [jobs addObject:[NSDictionary dictionaryWithObjectsAndKeys:
                candidate, @"line", [NSNumber numberWithInt:job], @"job", nil]];
            [queued addObject:candidate];
        }
        if (![queued isEqualToSet:_queuedLines]) changed = YES;
        [_queue setArray:jobs];
        [_queuedLines setSet:queued];
        unsigned int limit = VLESSLatencyWorkerLimit();
        while (spawn < _queue.count && _workers + spawn < limit) spawn++;
        _workers += spawn;
    }
    for (unsigned int i = 0; i < spawn; i++) {
        [NSThread detachNewThreadSelector:@selector(work) toTarget:self withObject:nil];
    }
    if (changed) [self postChange];
}

- (void)work {
    [NSThread setThreadPriority:0.2];
    for (;;) {
        NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
        NSString *line = nil;
        VLESSConfig *config = nil;
        int job = 0;
        BOOL datagram = NO;
        unsigned long generation = 0;
        BOOL empty = NO;
        @synchronized (self) {
            if (_queue.count == 0) {
                _workers--;
                empty = YES;
            } else {
                NSDictionary *jobDescription = [_queue objectAtIndex:0];
                line = [[jobDescription objectForKey:@"line"] retain];
                job = [[jobDescription objectForKey:@"job"] intValue];
                VLLatencyState *state = [self stateForLine:line];
                config = [state->config retain];
                generation = _generation;
                datagram = state->datagram;
                [_queue removeObjectAtIndex:0];
                [_queuedLines removeObject:line];
                [_running addObject:line];
            }
        }
        if (empty) {
            [pool drain];
            break;
        }
        int latency = -1;
        NSString *failure = nil;
        if (job == 0) {
            if (datagram) {
                latency = VLESSLatencyEcho([config host]);
            } else {
                int failureCode = 0;
                if (!VLESSLatencyConnect([config host], [config port], kVLESSLatencyConnectTimeout,
                                         &failureCode, &latency)) {
                    latency = -1;
                    failure = VLESSLatencyConnectFailureDescription(failureCode);
                }
            }
        } else {
            VLESSSession *session = [[VLESSSession alloc] initWithConfig:config];
            int probeLatency = -1;
            VLProbeResult probe = [session probeThroughHost:@"www.google.com" port:80
                                                    timeout:kVLESSLatencyProbeTimeout
                                              latencyMillis:&probeLatency];
            if (probe != VLProbeOK || probeLatency <= -1) {
                latency = -1;
                switch (probe) {
                    case VLProbeNoRoute: failure = @"Нет маршрута до сервера VLESS"; break;
                    case VLProbeTLSFailed: failure = @"Не удалось установить TLS-соединение"; break;
                    case VLProbeRejected: failure = @"Сервер VLESS отклонил проверку"; break;
                    case VLProbeUnsupported: failure = @"Сервер VLESS не поддерживается"; break;
                    default: failure = @"Проверка сервера VLESS не удалась"; break;
                }
            } else {
                latency = probeLatency;
            }
            [session release];
        }
        NSTimeInterval finishedAt = [NSDate timeIntervalSinceReferenceDate];
        unsigned long currentGeneration = (unsigned long)VLESSLatencyNetworkGeneration();
        @synchronized (self) {
            VLLatencyState *current = [self stateForLine:line];
            BOOL currentNetwork = currentGeneration == generation && generation == _generation;
            if (currentNetwork) {
                if (failure != nil) {
                    [current->failure release];
                    current->failure = [failure copy];
                }
                if (job != 0) {
                    current->checked = YES;
                    current->checkedAt = finishedAt;
                    if (latency < 0) {
                        current->checkFailures++;
                        if (current->checkFailures >= 3) {
                            memset(&current->checkSamples, 0, sizeof(current->checkSamples));
                        }
                    } else {
                        current->checkMs = VLESSLatencyAddSample(&current->checkSamples, latency);
                        current->checkFailures = 0;
                    }
                } else {
                    current->pingedAt = finishedAt;
                    if (latency < 0) {
                        current->pingFailures++;
                        if (current->pingFailures >= 3) {
                            memset(&current->pingSamples, 0, sizeof(current->pingSamples));
                            if (datagram) current->pingMs = -1;
                        }
                    } else {
                        current->pingMs = VLESSLatencyAddSample(&current->pingSamples, latency);
                        current->pingFailures = 0;
                    }
                }
                [_running removeObject:line];
            } else {
                [_running removeObject:line];
            }
            [config release];
            [line release];
            if (!currentNetwork) {
                [pool drain];
                continue;
            }
        }
        [self postChange];
        [pool drain];
    }
}

- (NSNumber *)latencyForLine:(NSString *)line {
    if (!line) return nil;
    @synchronized (self) {
        VLLatencyState *state = [_states objectForKey:line];
        if (!state || state->unsupported) return nil;
        if ([state unavailable]) return [NSNumber numberWithInt:-1];
        if (state->pingMs >= 0) return [NSNumber numberWithInt:state->pingMs];
        if (state->checkMs >= 0) return [NSNumber numberWithInt:state->checkMs];
        return nil;
    }
}

- (NSString *)failureForLine:(NSString *)line {
    if (!line) return nil;
    @synchronized (self) {
        VLLatencyState *state = [_states objectForKey:line];
        if (!state || ![state unavailable]) return nil;
        return [[state->failure retain] autorelease];
    }
}

- (BOOL)isTestingLine:(NSString *)line {
    if (!line) return NO;
    @synchronized (self) {
        return [_running containsObject:line] || [_queuedLines containsObject:line];
    }
}

@end
