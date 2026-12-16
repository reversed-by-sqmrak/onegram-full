
#import "MTOnegramWebSocketAttempt.h"

#import "MTOnegramWebSocketHandshakeGate.h"
#import "MTOnegramWebSocketInternal.h"
#import "MTOnegramWebSocketRoute.h"

#import "MTEncryption.h"
#import "MTLogging.h"
#import "MTNetworkUsageCalculationInfo.h"
#import "MTQueue.h"
#import "MTTcpConnection.h"
#import "MTTimer.h"

#import "GCDAsyncSocket.h"
#import "MTOnegramCoreTLSRoots.h"

#import <netinet/in.h>
#import <netinet/tcp.h>
#import <stdlib.h>
#import <sys/socket.h>

#if TARGET_OS_IPHONE
#import "../../../OnegramPlatform/OGPlatformVersion.h"
#endif

static NSString *const MTOnegramWebSocketErrorDomain = @"MTTcpConnectionOnegramWebSocket";

#if TARGET_OS_IPHONE
static NSString *const MTOnegramWebSocketOpenSSLServerName = @"GCDAsyncSocketOpenSSLServerName";
static NSString *const MTOnegramWebSocketOpenSSLAlternatePeerNames = @"GCDAsyncSocketOpenSSLAlternatePeerNames";
#endif

NSMutableDictionary *MTOnegramWebSocketEndpointPauses(void)
{
    static NSMutableDictionary *pauses = nil;
    if (pauses == nil)
        pauses = [[NSMutableDictionary alloc] init];
    return pauses;
}

double MTOnegramWebSocketTLSRetryTime = 0.0;

static NSString *MTOnegramWebSocketBase64(NSData *data)
{
    static const char table[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    if (data.length == 0)
        return @"";

    const uint8_t *bytes = data.bytes;
    NSUInteger length = data.length;
    NSMutableString *result = [[NSMutableString alloc] initWithCapacity:((length + 2) / 3) * 4];
    for (NSUInteger index = 0; index < length; index += 3)
    {
        uint32_t value = ((uint32_t)bytes[index]) << 16;
        if (index + 1 < length)
            value |= ((uint32_t)bytes[index + 1]) << 8;
        if (index + 2 < length)
            value |= bytes[index + 2];

        [result appendFormat:@"%c", table[(value >> 18) & 63]];
        [result appendFormat:@"%c", table[(value >> 12) & 63]];
        if (index + 1 < length)
            [result appendFormat:@"%c", table[(value >> 6) & 63]];
        else
            [result appendString:@"="];
        if (index + 2 < length)
            [result appendFormat:@"%c", table[value & 63]];
        else
            [result appendString:@"="];
    }
    return result;
}

@interface MTOnegramWebSocketAttempt () <GCDAsyncSocketDelegate>
{
    NSString *_path;
    NSString *_interface;
    NSTimeInterval _verificationTime;
    MTNetworkUsageCalculationInfo *_usageCalculationInfo;
    GCDAsyncSocket *_socket;
    MTTimer *_timer;
    NSString *_key;
    double _startedAt;
    double _begunAt;
    bool _begun;
    bool _gated;
    bool _tcpConnected;
    bool _secured;
    bool _stalled;
    bool _finished;
}

@end

@implementation MTOnegramWebSocketAttempt

- (instancetype)initWithRoute:(MTOnegramWebSocketRoute *)route path:(NSString *)path interface:(NSString *)interface verificationTime:(double)verificationTime usageCalculationInfo:(MTNetworkUsageCalculationInfo *)usageCalculationInfo
{
    self = [super init];
    if (self != nil)
    {
        _route = route;
        _path = path;
        _interface = interface;
        _verificationTime = verificationTime;
        _usageCalculationInfo = usageCalculationInfo;
        if (route.secure)
            _serverName = route.serverName != nil ? route.serverName : route.domain;
    }
    return self;
}

- (void)trace:(NSString *)stage detail:(NSString *)detail
{
    if (MTLogEnabled() == 1)
        MTLog(@"WSTRACE attempt=%p domain=%@ target=%@ sni=%@ stage=%@ %@", self, self.route.domain, self.route.target, self.serverName ?: @"none", stage, detail ?: @"none");
}

- (void)armTimer
{
    [_timer invalidate];
    __weak MTOnegramWebSocketAttempt *weakSelf = self;
    MTTimer *timer = [[MTTimer alloc] initWithTimeout:6.0 repeat:NO completion:^
    {
        [weakSelf handshakeTimedOut];
    } queue:[[MTTcpConnection tcpQueue] nativeQueue]];
    _timer = timer;
    [timer start];
}

- (void)start
{
    _startedAt = CFAbsoluteTimeGetCurrent();
    if (self.route.secure)
    {
        _gated = true;
        [[MTOnegramWebSocketHandshakeGate sharedGate] enqueueAttempt:self];
        if (!_begun && !_finished)
        {
            [self armTimer];
            [self trace:@"wait" detail:nil];
        }
    }
    else
    {
        [self begin];
    }
}

- (void)begin
{
    if (_finished || _begun)
        return;

    _begun = true;
    _begunAt = CFAbsoluteTimeGetCurrent();
    [self armTimer];

    GCDAsyncSocket *socket = [[GCDAsyncSocket alloc] initWithDelegate:self delegateQueue:[[MTTcpConnection tcpQueue] nativeQueue]];
    _socket = socket;
    _socket.usageCalculationInfo = _usageCalculationInfo;

    NSTimeInterval waited = _begunAt - _startedAt;
    if (waited >= 0.05)
        [self trace:@"connect" detail:[NSString stringWithFormat:@"waited=%.0fms", waited * 1000.0]];
    else
        [self trace:@"connect" detail:nil];

    NSError *error = nil;
    BOOL connected = [_socket connectToHost:self.route.target onPort:self.route.port viaInterface:_interface withTimeout:6.0 error:&error];
    if (!connected || error != nil)
        [self failWithError:error rejected:NO];
}

- (void)handshakeTimedOut
{
    if (_finished)
        return;

    if (_begun)
    {
        if (!_tcpConnected)
            [self endpointUnreachable];

        _stalled = self.route.secure && _tcpConnected && !_secured;
        NSString *description = _stalled ? @"WebSocket TLS handshake timed out" : @"WebSocket handshake timed out";
        NSError *error = [NSError errorWithDomain:MTOnegramWebSocketErrorDomain code:3 userInfo:@{NSLocalizedDescriptionKey: description}];
        [self failWithError:error rejected:NO];
    }
    else
    {
        _skipped = true;
        NSString *description = [NSString stringWithFormat:@"WebSocket handshake to %@ postponed to stay under the network's TLS handshake limit", self.route.target];
        NSError *error = [NSError errorWithDomain:MTOnegramWebSocketErrorDomain code:5 userInfo:@{NSLocalizedDescriptionKey: description}];
        [self failWithError:error rejected:NO];
    }
}

- (void)endpointUnreachable
{
    MTOnegramWebSocketEndpointPauses()[self.route.endpoint] = @(CFAbsoluteTimeGetCurrent() + 120.0);

    if (_gated)
        [[MTOnegramWebSocketHandshakeGate sharedGate] dropWaitingAttemptsForServer:self.route.target];
}

- (void)skipUnreachableEndpoint
{
    if (_finished)
        return;

    _skipped = true;
    NSString *description = [NSString stringWithFormat:@"%@ does not accept connections on this network", self.route.endpoint];
    NSError *error = [NSError errorWithDomain:MTOnegramWebSocketErrorDomain code:6 userInfo:@{NSLocalizedDescriptionKey: description}];
    [self failWithError:error rejected:NO];
}

- (void)cancel
{
    if (_finished)
        return;

    _finished = true;
    [_timer invalidate];
    _timer = nil;
    [_socket setDelegate:nil];
    [_socket disconnect];
    _socket = nil;

    if (_gated)
        [[MTOnegramWebSocketHandshakeGate sharedGate] attemptFinished:self stalled:NO succeeded:NO];
}

- (GCDAsyncSocket *)detachSocket
{
    GCDAsyncSocket *socket = _socket;
    _socket = nil;
    return socket;
}

- (void)failWithError:(NSError *)error rejected:(bool)rejected
{
    if (_finished)
        return;

    _finished = true;
    _error = error;
    _rejected = rejected;

    [_timer invalidate];
    _timer = nil;
    [_socket setDelegate:nil];
    [_socket disconnect];
    _socket = nil;

    if (_stalled)
        MTOnegramWebSocketTLSRetryTime = CFAbsoluteTimeGetCurrent() + 1800.0;

    if (_gated)
        [[MTOnegramWebSocketHandshakeGate sharedGate] attemptFinished:self stalled:_stalled succeeded:NO];

    [self trace:@"fail" detail:error.localizedDescription];

    id<MTOnegramWebSocketAttemptDelegate> delegate = self.delegate;
    [delegate onegramWebSocketAttemptFailed:self];
}

- (void)socket:(GCDAsyncSocket *)socket didConnectToHost:(NSString *)host port:(uint16_t)port
{
    if (_finished || _socket != socket)
        return;

    [socket performBlock:^
    {
        int socketFd = [self->_socket socketFD];
        if (socketFd >= 0)
        {
            int noDelay = 1;
            setsockopt(socketFd, IPPROTO_TCP, TCP_NODELAY, &noDelay, sizeof(noDelay));
            int bufferSize = 0x40000;
            setsockopt(socketFd, SOL_SOCKET, SO_RCVBUF, &bufferSize, sizeof(bufferSize));
            setsockopt(socketFd, SOL_SOCKET, SO_SNDBUF, &bufferSize, sizeof(bufferSize));
        }
    }];

    _tcpConnected = true;
    [MTOnegramWebSocketEndpointPauses() removeObjectForKey:self.route.endpoint];

    [self trace:@"tcp" detail:[NSString stringWithFormat:@"host=%@ port=%d", host ?: @"none", (int)port]];

    if (self.route.secure)
    {
        NSMutableDictionary *settings = [NSMutableDictionary dictionaryWithObject:self.route.domain forKey:(NSString *)kCFStreamSSLPeerName];
#if TARGET_OS_IPHONE
        if (OGPlatformMajorVersion() < 7 || self.route.serverName != nil)
        {
            NSData *trustedCertificates = [NSData dataWithBytes:MTOnegramCoreTLSRoots length:sizeof(MTOnegramCoreTLSRoots) - 1];
            settings[GCDAsyncSocketUseOpenSSL] = @YES;
            settings[GCDAsyncSocketOpenSSLTrustedCertificates] = trustedCertificates;
            settings[GCDAsyncSocketOpenSSLVerificationTime] = @(_verificationTime);
            settings[GCDAsyncSocketOpenSSLSplitClientHello] = @YES;

            if (self.route.serverName != nil)
            {
                settings[MTOnegramWebSocketOpenSSLServerName] = self.route.serverName;
                settings[MTOnegramWebSocketOpenSSLAlternatePeerNames] = @[@"web.telegram.org", @"telegram.org"];
            }
        }
#endif
        [socket startTLS:settings];
    }
    else
    {
        [self requestUpgrade];
    }
}

- (void)socketDidSecure:(GCDAsyncSocket *)socket
{
    if (_finished || _socket != socket)
        return;

    _secured = true;
    [self trace:@"tls" detail:nil];
    [self requestUpgrade];
}

- (void)requestUpgrade
{
    uint8_t randomBytes[16];
    arc4random_buf(randomBytes, sizeof(randomBytes));
    _key = MTOnegramWebSocketBase64([NSData dataWithBytes:randomBytes length:sizeof(randomBytes)]);

    NSString *request = [NSString stringWithFormat:@"GET %@ HTTP/1.1\r\nHost: %@\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: %@\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Protocol: binary\r\nOrigin: %@\r\nUser-Agent: %@\r\n\r\n", _path, self.route.domain, _key, @"https://web.telegram.org", @"Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"];

    NSTimeInterval remaining = 6.0 - (CFAbsoluteTimeGetCurrent() - _begunAt);
    NSTimeInterval timeout = remaining > 1.0 ? remaining : 1.0;
    [_socket writeData:[request dataUsingEncoding:NSUTF8StringEncoding] withTimeout:timeout tag:0];
    [_socket readDataToData:[@"\r\n\r\n" dataUsingEncoding:NSUTF8StringEncoding] withTimeout:timeout maxLength:0x8000 tag:1000];
}

- (void)socket:(GCDAsyncSocket *)socket didReadData:(NSData *)data withTag:(long)tag
{
    if (_finished || _socket != socket || tag != 1000)
        return;

    NSString *response = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    NSArray *lines = [response componentsSeparatedByString:@"\r\n"];
    NSString *statusLine = lines.count != 0 ? lines[0] : @"";

    NSString *accept = nil;
    for (NSString *line in lines)
    {
        NSRange colonRange = [line rangeOfString:@":"];
        if (colonRange.location == NSNotFound)
            continue;

        NSString *name = [[line substringToIndex:colonRange.location] lowercaseString];
        if ([name isEqualToString:@"sec-websocket-accept"])
        {
            NSString *value = [line substringFromIndex:colonRange.location + 1];
            accept = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        }
    }

    NSString *key = _key ?: @"";
    NSString *acceptSource = [NSString stringWithFormat:@"%@258EAFA5-E914-47DA-95CA-C5AB0DC85B11", key];
    NSData *digest = MTSha1([acceptSource dataUsingEncoding:NSUTF8StringEncoding]);
    NSString *expectedAccept = MTOnegramWebSocketBase64(digest);

    bool accepted = false;
    if ([statusLine rangeOfString:@" 101 "].location != NSNotFound && accept.length != 0)
        accepted = [accept isEqualToString:expectedAccept];

    NSString *statusForLog = statusLine.length != 0 ? statusLine : @"empty";
    [self trace:@"http" detail:[NSString stringWithFormat:@"status=%@ acceptValid=%d", statusForLog, accepted ? 1 : 0]];

    if (accepted)
    {
        _finished = true;
        [_timer invalidate];
        _timer = nil;
        _latency = CFAbsoluteTimeGetCurrent() - _begunAt;
        [self trace:@"open" detail:[NSString stringWithFormat:@"latency=%.0fms", _latency * 1000.0]];

        if (_gated)
            [[MTOnegramWebSocketHandshakeGate sharedGate] attemptFinished:self stalled:NO succeeded:YES];

        id<MTOnegramWebSocketAttemptDelegate> delegate = self.delegate;
        [delegate onegramWebSocketAttemptOpened:self];
    }
    else
    {
        NSString *statusForError = statusLine.length != 0 ? statusLine : @"empty response";
        NSString *description = [NSString stringWithFormat:@"WebSocket handshake rejected by %@: %@", self.route.domain, statusForError];
        NSError *error = [NSError errorWithDomain:MTOnegramWebSocketErrorDomain code:2 userInfo:@{NSLocalizedDescriptionKey: description}];
        [self failWithError:error rejected:YES];
    }
}

- (void)socketDidDisconnect:(GCDAsyncSocket *)socket withError:(NSError *)error
{
    if (_finished || _socket != socket)
        return;

    if (!_tcpConnected)
    {
        if ([error.domain isEqualToString:NSPOSIXErrorDomain])
        {
            if (error.code == 60 || error.code == 61)
                [self endpointUnreachable];
        }
        else if ([error.domain isEqualToString:GCDAsyncSocketErrorDomain] && error.code == 3)
        {
            [self endpointUnreachable];
        }
    }

    if (self.route.secure && _tcpConnected && !_secured)
    {
        bool stalled = false;
        if (error == nil)
        {
            stalled = true;
        }
        else if ([error.domain isEqualToString:NSPOSIXErrorDomain])
        {
            stalled = error.code == 54 || error.code == 32;
        }
        else if ([error.domain isEqualToString:GCDAsyncSocketErrorDomain])
        {
            stalled = error.code == 7;
        }
        _stalled = stalled;
    }

    if (error != nil)
    {
        [self failWithError:error rejected:NO];
    }
    else
    {
        NSError *closeError = [NSError errorWithDomain:MTOnegramWebSocketErrorDomain code:4 userInfo:@{NSLocalizedDescriptionKey: @"WebSocket connection closed during handshake"}];
        [self failWithError:closeError rejected:NO];
    }
}

@end
