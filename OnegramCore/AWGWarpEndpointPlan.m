#import "AWGWarpEndpointPlan.h"
#import "AWGConfig.h"
#import "AWGWarpRegistrar.h"
#import "OGCoreSupport.h"

typedef struct {
    int transport;
    int kind;
    const char *host;
} AWGWarpAttemptProfile;

static const AWGWarpAttemptProfile kWarpAttemptProfiles[8] = {
    {0, 1, "www.google.com"},
    {0, 1, "vk.com"},
    {2, 0, NULL},
    {0, 2, "www.google.com"},
    {1, 0, NULL},
    {0, 1, "yandex.ru"},
    {0, 3, NULL},
    {0, 4, NULL}
};

@implementation AWGWarpEndpointPlan {
    NSArray *_ports;
    NSMutableArray *_queue;
    NSMutableSet *_tried;
    unsigned int _attempt;
    unsigned int _failures;
}

static NSString *AWGWarpHexSignature(NSData *data) {
    if (!data) return nil;
    NSMutableString *text = [NSMutableString stringWithString:@"<b 0x"];
    const uint8_t *bytes = data.bytes;
    for (NSUInteger i = 0; i < data.length; i++) [text appendFormat:@"%02x", bytes[i]];
    [text appendString:@">"];
    return text;
}

static NSString *AWGWarpAttemptName(unsigned int attempt) {
    const AWGWarpAttemptProfile *profile = &kWarpAttemptProfiles[attempt & 7];
    if ((attempt & 7) == 2) return @"MASQUE HTTP/2";
    if ((attempt & 7) == 4) return @"MASQUE HTTP/3";
    if (profile->kind == 1 && profile->host) return [NSString stringWithFormat:@"QUIC %s", profile->host];
    if (profile->kind == 2 && profile->host) return [NSString stringWithFormat:@"DNS %s", profile->host];
    if (profile->kind == 3) return @"STUN";
    if (profile->kind == 4) return @"SIP";
    return @"";
}

- (instancetype)initWithConfig:(AWGConfig *)config {
    self = [super init];
    if (self) {
        _ports = [[config preferredPorts] copy];
        _queue = [[NSMutableArray alloc] init];
        _tried = [[NSMutableSet alloc] init];
        NSInteger stored = [[NSUserDefaults standardUserDefaults] integerForKey:@"awg_warp_obfuscation"];
        _attempt = (stored > -1 && stored < 8) ? (unsigned int)stored : 0;
        [self queueAroundEndpoint:[config peerEndpoint] startingWithIt:YES];
    }
    return self;
}

- (void)dealloc {
    [_ports release];
    [_queue release];
    [_tried release];
    [super dealloc];
}

- (void)queueAroundEndpoint:(NSString *)endpoint startingWithIt:(BOOL)startingWithIt {
    [_queue removeAllObjects];
    [_tried removeAllObjects];
    if (endpoint.length == 0) return;
    if (startingWithIt) [_queue addObject:endpoint];
    NSString *host = nil;
    NSRange colon = [endpoint rangeOfString:@":" options:NSBackwardsSearch];
    if (colon.location != NSNotFound && colon.location != 0) {
        host = [endpoint substringToIndex:colon.location];
    }
    if (host.length > 0) {
        for (NSNumber *port in _ports) {
            NSString *candidate = [NSString stringWithFormat:@"%@:%@", host, port];
            if (![candidate isEqualToString:endpoint]) [_queue addObject:candidate];
        }
    }
    if (!startingWithIt) [_queue addObject:endpoint];
}

- (NSString *)nextEndpoint {
    for (;;) {
        if (_queue.count == 0) break;
        NSString *endpoint = [[[_queue objectAtIndex:0] retain] autorelease];
        [_queue removeObjectAtIndex:0];
        if (![_tried containsObject:endpoint]) {
            [_tried addObject:endpoint];
            return endpoint;
        }
    }
    if (_tried.count >= 256) [_tried removeAllObjects];
    NSString *endpoint = [AWGWarpRegistrar randomWarpEndpoint];
    for (unsigned int i = 0; i < 16 && [_tried containsObject:endpoint]; i++) {
        endpoint = [AWGWarpRegistrar randomWarpEndpoint];
    }
    [_tried addObject:endpoint];
    return endpoint;
}

- (int)upcomingTransport {
    return kWarpAttemptProfiles[_attempt & 7].transport;
}

- (int)prepareConfig:(AWGConfig *)config {
    AWGWarpAttemptProfile profile = kWarpAttemptProfiles[_attempt & 7];
    if (_attempt == 2 || _attempt == 4) {
        DLog(@"[warp] trying %@", AWGWarpAttemptName(_attempt));
    } else {
        NSString *endpoint = [self nextEndpoint];
        [config setPeerEndpoint:endpoint];
        NSString *i1 = nil;
        NSString *i2 = nil;
        if (profile.kind == 2 && profile.host) {
            uint32_t randomValue = arc4random();
            uint8_t header[12] = {(uint8_t)(randomValue >> 8), (uint8_t)randomValue, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1};
            NSMutableData *dns = [NSMutableData dataWithBytes:header length:sizeof(header)];
            for (NSString *label in [[NSString stringWithUTF8String:profile.host] componentsSeparatedByString:@"."]) {
                NSData *bytes = [label dataUsingEncoding:NSASCIIStringEncoding];
                if (bytes.length != 0 && bytes.length <= 63) {
                    uint8_t length = (uint8_t)bytes.length;
                    [dns appendBytes:&length length:1];
                    [dns appendData:bytes];
                }
            }
            static const uint8_t qtype[5] = {0x00, 0x00, 0x01, 0x00, 0x01};
            static const uint8_t qtrailer[11] = {0x00, 0x00, 0x29, 0x10, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00};
            [dns appendBytes:qtype length:sizeof(qtype)];
            [dns appendBytes:qtrailer length:sizeof(qtrailer)];
            i1 = AWGWarpHexSignature(dns);
        } else if (profile.kind == 3) {
            uint8_t bytes[20];
            static const uint8_t base[18] = {0x00, 0x01, 0x00, 0x00, 0x21, 0x12, 0xa4, 0x42, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
            memcpy(bytes, base, sizeof(base));
            for (int i = 8; i < 20; i++) bytes[i] = (uint8_t)arc4random();
            i1 = AWGWarpHexSignature([NSData dataWithBytes:bytes length:sizeof(bytes)]);
        } else if (profile.kind == 4) {
            NSString *invite = @"INVITE sip:bob@biloxi.com SIP/2.0\nVia: SIP/2.0/UDP pc33.atlanta.com;branch=z9hG4bK776asdhds\nMax-Forwards: 70\nTo: Bob <sip:bob@biloxi.com>\nFrom: Alice <sip:alice@atlanta.com>;tag=1928301774\nCall-ID: a84b4c76e66710@pc33.atlanta.com\nCSeq: 314159 INVITE\nContact: <sip:alice@pc33.atlanta.com>\nContent-Type: application/sdp\nContent-Length: 0\n\n";
            NSString *trying = @"SIP/2.0 100 Trying\nVia: SIP/2.0/UDP pc33.atlanta.com;branch=z9hG4bK776asdhds\nTo: Bob <sip:bob@biloxi.com>\nFrom: Alice <sip:alice@atlanta.com>;tag=1928301774\nCall-ID: a84b4c76e66710@pc33.atlanta.com\nCSeq: 314159 INVITE\nContent-Length: 0\n\n";
            NSString *crlfInvite = [invite stringByReplacingOccurrencesOfString:@"\n" withString:@"\r\n"];
            NSString *crlfTrying = [trying stringByReplacingOccurrencesOfString:@"\n" withString:@"\r\n"];
            i1 = AWGWarpHexSignature([crlfInvite dataUsingEncoding:NSUTF8StringEncoding]);
            i2 = AWGWarpHexSignature([crlfTrying dataUsingEncoding:NSUTF8StringEncoding]);
        }
        [config setI1:i1];
        [config setI2:i2];
        [config setI3:nil];
        [config setI4:nil];
        [config setI5:nil];
        DLog(@"[warp] trying %@ disguised as %@", [config peerEndpoint], AWGWarpAttemptName(_attempt));
    }
    return profile.transport;
}

- (void)noteWorkingConfig:(AWGConfig *)config {
    _failures = 0;
    if (_attempt == 2 || _attempt == 4) {
        DLog(@"[warp] %@ carries traffic", AWGWarpAttemptName(_attempt));
    } else {
        [self queueAroundEndpoint:[config peerEndpoint] startingWithIt:NO];
        DLog(@"[warp] %@ carries traffic disguised as %@", [config peerEndpoint], AWGWarpAttemptName(_attempt));
    }
    NSInteger stored = [[NSUserDefaults standardUserDefaults] integerForKey:@"awg_warp_obfuscation"];
    unsigned int storedAttempt = (stored > -1 && stored < 8) ? (unsigned int)stored : 0;
    if (storedAttempt != _attempt) {
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        [defaults setInteger:(NSInteger)_attempt forKey:@"awg_warp_obfuscation"];
        [defaults synchronize];
    }
}

- (void)noteFailedConfig:(AWGConfig *)config {
    if (_attempt == 2 || _attempt == 4) {
        DLog(@"[warp] %@ was cut", AWGWarpAttemptName(_attempt));
    } else {
        DLog(@"[warp] %@ disguised as %@ was cut", [config peerEndpoint], AWGWarpAttemptName(_attempt));
    }
    _attempt = (_attempt + 1) & 7;
    _failures++;
    if ((_failures & 7) == 0) [_queue removeAllObjects];
}

- (void)skipUnavailableTransport {
    DLog(@"[warp] %@ is unavailable right now, moving on", AWGWarpAttemptName(_attempt));
    _attempt = (_attempt + 1) & 7;
}

@end
