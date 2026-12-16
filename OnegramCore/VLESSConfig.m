#import "VLESSConfig.h"
#import "VLESSProtocol.h"
#import "VLESSEncoding.h"
#import "OGCoreJSON.h"
#import "AWGConfig.h"
#import "AWGCrypto.h"
#import "OGShadowsocks.h"
#import "OGProxy.h"
#import "VLEncryption.h"
#import "VLMux.h"

extern const char *VLUserAgentChrome(void);
extern const char *VLUserAgentFirefox(void);
extern const char *VLUserAgentEdge(void);
#include <arpa/inet.h>

static NSString *VLUnescape(NSString *s) {
    if (!s.length) return s;
    return [s stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] ?: s;
}

static NSData *VLDecodeBase64(NSString *text) {
    NSData *encoded = [text dataUsingEncoding:NSASCIIStringEncoding allowLossyConversion:NO];
    if (!encoded) return nil;
    NSMutableData *decoded = [NSMutableData dataWithLength:encoded.length];
    size_t length = 0;
    if (!VLDecodeBase64Bytes(encoded.bytes, encoded.length, decoded.mutableBytes, decoded.length, &length)) return nil;
    [decoded setLength:length];
    return decoded;
}

static NSString *VLString(id value) {
    return [value isKindOfClass:[NSString class]] ? value : nil;
}

static NSDictionary *VLDictionary(id value) {
    return [value isKindOfClass:[NSDictionary class]] ? value : nil;
}

static NSArray *VLArray(id value) {
    return [value isKindOfClass:[NSArray class]] ? value : nil;
}

static NSString *VLEscape(NSString *text) {
    return [(NSString *)CFURLCreateStringByAddingPercentEscapes(NULL, (CFStringRef)text, NULL,
        CFSTR(":/?#[]@!$&'()*+,;=%"), kCFStringEncodingUTF8) autorelease];
}

static void VLAddJSONLines(id object, NSMutableArray *lines) {
    if ([object isKindOfClass:[NSArray class]]) {
        for (id entry in object) VLAddJSONLines(entry, lines);
        return;
    }
    NSDictionary *configuration = VLDictionary(object);
    NSArray *outbounds = VLArray([configuration objectForKey:@"outbounds"]);
    if (outbounds) {
        for (id outbound in outbounds) VLAddJSONLines(outbound, lines);
        return;
    }
    if (![[configuration objectForKey:@"protocol"] isEqual:@"vless"]) return;
    NSDictionary *stream = VLDictionary([configuration objectForKey:@"streamSettings"]);
    NSString *security = VLString([stream objectForKey:@"security"]) ?: @"none";
    NSDictionary *tls = VLDictionary([stream objectForKey:[security isEqualToString:@"reality"] ? @"realitySettings" : @"tlsSettings"]);
    NSDictionary *settings = VLDictionary([configuration objectForKey:@"settings"]);
    for (id item in VLArray([settings objectForKey:@"vnext"])) {
        NSDictionary *server = VLDictionary(item);
        NSString *host = VLString([server objectForKey:@"address"]);
        id portValue = [server objectForKey:@"port"];
        if (!host.length || ![portValue isKindOfClass:[NSNumber class]]) continue;
        NSInteger port = [portValue integerValue];
        if (port < 1 || port > 65535 || [portValue doubleValue] != port) continue;
        if ([host rangeOfString:@":"].location != NSNotFound) host = [NSString stringWithFormat:@"[%@]", host];
        for (id userValue in VLArray([server objectForKey:@"users"])) {
            NSDictionary *user = VLDictionary(userValue);
            NSString *uuid = VLString([user objectForKey:@"id"]);
            if (!uuid.length) continue;
            NSMutableDictionary *query = [NSMutableDictionary dictionaryWithObjectsAndKeys:
                security, @"security", VLString([stream objectForKey:@"network"]) ?: @"tcp", @"type", nil];
            NSDictionary *values = [NSDictionary dictionaryWithObjectsAndKeys:
                VLString([tls objectForKey:@"serverName"]) ?: @"", @"sni",
                VLString([tls objectForKey:@"publicKey"]) ?: VLString([tls objectForKey:@"password"]) ?: @"", @"pbk",
                VLString([tls objectForKey:@"shortId"]) ?: @"", @"sid",
                VLString([tls objectForKey:@"fingerprint"]) ?: @"chrome", @"fp",
                VLString([user objectForKey:@"flow"]) ?: @"", @"flow",
                VLString([user objectForKey:@"encryption"]) ?: @"none", @"encryption", nil];
            [query addEntriesFromDictionary:values];
            NSArray *alpn = VLArray([tls objectForKey:@"alpn"]);
            BOOL validALPN = YES;
            for (id proto in alpn) if (!VLString(proto)) validALPN = NO;
            if (!validALPN) continue;
            if (alpn.count) [query setObject:[alpn componentsJoinedByString:@","] forKey:@"alpn"];
            if ([[tls objectForKey:@"allowInsecure"] isKindOfClass:[NSNumber class]] && [[tls objectForKey:@"allowInsecure"] boolValue]) [query setObject:@"1" forKey:@"allowinsecure"];
            NSDictionary *tcp = VLDictionary([stream objectForKey:@"tcpSettings"]);
            NSString *headerType = VLString([VLDictionary([tcp objectForKey:@"header"]) objectForKey:@"type"]);
            if (headerType) [query setObject:headerType forKey:@"headertype"];
            NSMutableArray *pairs = [NSMutableArray array];
            for (NSString *key in [[query allKeys] sortedArrayUsingSelector:@selector(compare:)])
                [pairs addObject:[NSString stringWithFormat:@"%@=%@", key, VLEscape([query objectForKey:key])]];
            NSString *name = VLString([configuration objectForKey:@"remarks"]) ?: VLString([configuration objectForKey:@"tag"]) ?: host;
            NSString *line = [NSString stringWithFormat:@"vless://%@@%@:%ld?%@#%@", VLEscape(uuid), host, (long)port,
                [pairs componentsJoinedByString:@"&"], VLEscape(name)];
            if ([VLESSConfig configFromURI:line] && ![lines containsObject:line]) [lines addObject:line];
        }
    }
}

static NSDictionary *VLParseQuery(NSString *query) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSString *pair in [query componentsSeparatedByString:@"&"]) {
        if (!pair.length) continue;
        NSRange eq = [pair rangeOfString:@"="];
        if (eq.location == NSNotFound) {
            [out setObject:@"" forKey:[pair lowercaseString]];
            continue;
        }
        NSString *k = [VLUnescape([pair substringToIndex:eq.location]) lowercaseString];
        NSString *v = VLUnescape([pair substringFromIndex:eq.location + 1]);
        if (k.length) [out setObject:v ?: @"" forKey:k];
    }
    return out;
}

static NSString *VLConfigStringValue(id value) {
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value isKindOfClass:[NSNumber class]]) return [value stringValue];
    return nil;
}

static NSString *VLConfigDecode(NSString *text) {
    if (text.length == 0) return text;
    return [text stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] ?: text;
}

static BOOL VLConfigEncryptionIsPlain(NSString *encryption) {
    return VLEncryptionIsPlain([encryption UTF8String] ?: "") != 0;
}

static BOOL VLConfigParseHostPort(NSString *text, NSString **outHost, uint16_t *outPort) {
    if (![text isKindOfClass:[NSString class]] || text.length == 0) return NO;
    NSString *host = nil;
    NSString *portText = nil;
    if ([text hasPrefix:@"["]) {
        NSRange close = [text rangeOfString:@"]"];
        if (close.location == NSNotFound || close.location + 1 >= text.length ||
            [text characterAtIndex:close.location + 1] != ':') return NO;
        host = [text substringWithRange:NSMakeRange(1, close.location - 1)];
        portText = [text substringFromIndex:close.location + 2];
    } else {
        NSRange colon = [text rangeOfString:@":" options:NSBackwardsSearch];
        if (colon.location == NSNotFound) {
            host = text;
            portText = @"0";
        } else {
            host = [text substringToIndex:colon.location];
            portText = [text substringFromIndex:colon.location + 1];
        }
    }
    if (host.length == 0 || [host rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) return NO;
    BOOL ipv6 = [host rangeOfString:@":"].location != NSNotFound;
    if (!ipv6 && [host rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@" /?#@[]\\\r\n\t"]].location != NSNotFound) return NO;
    if (portText.length == 0 || [portText rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location != NSNotFound) return NO;
    NSInteger port = [portText integerValue];
    if (port < 0 || port > 65535) return NO;
    if (outHost) *outHost = host;
    if (outPort) *outPort = (uint16_t)port;
    return YES;
}

static BOOL VLConfigSplitURI(NSString *uri, NSString **outScheme, NSString **outUserInfo,
                             NSString **outHostPort, NSString **outPath,
                             NSDictionary **outQuery, NSString **outName) {
    if (![uri isKindOfClass:[NSString class]]) return NO;
    NSString *s = [uri stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSRange scheme = [s rangeOfString:@"://"];
    if (scheme.location == NSNotFound) return NO;
    NSString *schemeName = [[s substringToIndex:scheme.location] lowercaseString];
    s = [s substringFromIndex:NSMaxRange(scheme)];
    NSString *name = nil;
    NSRange hash = [s rangeOfString:@"#"];
    if (hash.location != NSNotFound) {
        name = VLConfigDecode([s substringFromIndex:hash.location + 1]);
        s = [s substringToIndex:hash.location];
    }
    NSDictionary *query = nil;
    NSRange question = [s rangeOfString:@"?"];
    if (question.location != NSNotFound) {
        query = VLParseQuery([s substringFromIndex:question.location + 1]);
        s = [s substringToIndex:question.location];
    }
    NSString *userInfo = nil;
    NSRange at = [s rangeOfString:@"@" options:NSBackwardsSearch];
    if (at.location != NSNotFound) {
        userInfo = [s substringToIndex:at.location];
        s = [s substringFromIndex:at.location + 1];
    }
    NSString *path = nil;
    NSRange slash = [s rangeOfString:@"/"];
    if (slash.location != NSNotFound) {
        NSRange colonBefore = [s rangeOfString:@":" options:0 range:NSMakeRange(0, slash.location)];
        if (colonBefore.location != NSNotFound) {
            path = [s substringFromIndex:slash.location];
            s = [s substringToIndex:slash.location];
        }
    }
    if (outScheme) *outScheme = schemeName;
    if (outUserInfo) *outUserInfo = VLConfigDecode(userInfo);
    if (outHostPort) *outHostPort = s;
    if (outPath) *outPath = path;
    if (outQuery) *outQuery = query ?: [NSDictionary dictionary];
    if (outName) *outName = name;
    return YES;
}

static BOOL VLConfigParseIntPair(id value, int *outFirst, int *outSecond) {
    int first = 0, second = 0;
    if (value == nil || value == [NSNull null]) {
        if (outFirst) *outFirst = 0;
        if (outSecond) *outSecond = 0;
        return YES;
    }
    if ([value isKindOfClass:[NSNumber class]]) {
        first = second = [value intValue];
    } else if ([value isKindOfClass:[NSString class]]) {
        NSArray *parts = [value componentsSeparatedByString:@"-"];
        if (parts.count > 2) return NO;
        NSString *a = [[parts objectAtIndex:0] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (a.length == 0 || [a rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location != NSNotFound) return NO;
        first = [a intValue];
        if (parts.count == 2) {
            NSString *b = [[parts objectAtIndex:1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (b.length == 0 || [b rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location != NSNotFound) return NO;
            second = [b intValue];
        } else {
            second = first;
        }
    } else {
        return NO;
    }
    if (outFirst) *outFirst = first;
    if (outSecond) *outSecond = second;
    return YES;
}

static BOOL VLConfigPlacement(id value, int *outPlacement) {
    if (value == nil || value == [NSNull null]) {
        if (outPlacement) *outPlacement = 0;
        return YES;
    }
    if (![value isKindOfClass:[NSString class]]) return NO;
    NSString *s = [[value lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    int placement;
    if ([s isEqualToString:@"header"]) placement = 2;
    else if ([s isEqualToString:@"query"]) placement = 3;
    else if ([s isEqualToString:@"path"]) placement = 1;
    else if ([s isEqualToString:@"cookie"]) placement = 4;
    else if ([s isEqualToString:@"body"]) placement = 4;
    else if ([s isEqualToString:@"none"] || s.length == 0) placement = 0;
    else return NO;
    if (outPlacement) *outPlacement = placement;
    return YES;
}

static void VLTransportDefaultOptions(VLTransportOptions *options, int kind) {
    memset(options, 0, sizeof(*options));
    options->var0 = kind;
    strlcpy(options->var4, "/", sizeof(options->var4));
    options->var11 = 0;
    options->var12.var0 = 100;
    options->var12.var1 = 1000;
    options->var14 = 4;
    strlcpy(options->var15, "x_padding", sizeof(options->var15));
    strlcpy(options->var16, "X-Padding", sizeof(options->var16));
    options->var19.var0 = 1000000;
    options->var19.var1 = 1000000;
    strlcpy(options->var20, "POST", sizeof(options->var20));
    options->var21 = 0;
    options->var25 = 0;
    options->var27 = 5;
    strlcpy(options->var28, "X-Data", sizeof(options->var28));
    VLMuxDefaultLimits((VLMuxLimits *)&options->var34);
    if (kind == 2) {
        options->var30.var0 = 30;
        options->var30.var1 = 30;
        options->var31 = 45;
        options->var32 = 15;
    } else {
        memset(&options->var34, 0, sizeof(options->var34));
        options->var34.var1.var0 = 1;
        options->var34.var1.var1 = 1;
        options->var32 = 20;
    }
}

static const char *VLTransportUserAgent(const char *name) {
    if (name == NULL) return "grpc-go/1.79.1";
    if (strcmp(name, "chrome") == 0) return VLUserAgentChrome();
    if (strcmp(name, "firefox") == 0) return VLUserAgentFirefox();
    if (strcmp(name, "edge") == 0) return VLUserAgentEdge();
    return "grpc-go/1.79.1";
}

static BOOL VLTransportGRPCPath(const char *serviceName, int multi,
                                char *output, size_t capacity) {
    if (output == NULL || capacity == 0) return NO;
    const char *suffix = multi ? "/TunMulti" : "/Tun";
    if (serviceName == NULL || serviceName[0] == 0) {
        int length = snprintf(output, capacity, "%s", suffix);
        return length > 0 && (size_t)length < capacity;
    }
    size_t serviceLength = strlen(serviceName);
    while (serviceLength > 1 && serviceName[serviceLength - 1] == '/')
        serviceLength--;
    int length;
    if (serviceName[0] == '/') {
        length = snprintf(output, capacity, "%.*s%s",
                          (int)serviceLength, serviceName,
                          serviceLength == 1 ? suffix + 1 : suffix);
    } else {
        length = snprintf(output, capacity, "/%.*s%s",
                          (int)serviceLength, serviceName, suffix);
    }
    return length > 0 && (size_t)length < capacity;
}

@implementation VLESSConfig

+ (instancetype)configFromURI:(NSString *)uri {
    if (![uri isKindOfClass:[NSString class]] || uri.length > 16384) return nil;
    NSString *s = [uri stringByTrimmingCharactersInSet:
                   [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *lower = [s lowercaseString];
    if (![lower hasPrefix:@"vless://"]) {
        VLESSConfig *c = [[[VLESSConfig alloc] init] autorelease];
        BOOL parsed = NO;
        if ([lower hasPrefix:@"vmess://"]) parsed = [c parseVMessURI:s];
        else if ([lower hasPrefix:@"ss://"]) parsed = [c parseShadowsocksURI:s];
        else if ([lower hasPrefix:@"hysteria2://"] || [lower hasPrefix:@"hy2://"] || [lower hasPrefix:@"hysteria://"]) parsed = [c parseHysteriaURI:s];
        else if ([lower hasPrefix:@"wireguard://"] || [lower hasPrefix:@"wg://"]) parsed = [c parseWireGuardURI:s];
        else if ([lower hasPrefix:@"trojan://"]) parsed = [c parseStandardURI:s protocol:1];
        else if ([lower hasPrefix:@"socks5://"] || [lower hasPrefix:@"socks://"]) parsed = [c parseProxyURI:s protocol:4 secure:NO];
        else if ([lower hasPrefix:@"http://"]) parsed = [c parseProxyURI:s protocol:5 secure:NO];
        else if ([lower hasPrefix:@"https://"]) parsed = [c parseProxyURI:s protocol:5 secure:YES];
        if (parsed && c.host.length != 0 && c.port != 0) return c;
        if (parsed && c.protocol == 6) return c;
        return nil;
    }
    s = [s substringFromIndex:8];

    VLESSConfig *c = [[[VLESSConfig alloc] init] autorelease];

    NSRange hash = [s rangeOfString:@"#"];
    if (hash.location != NSNotFound) {
        c.name = VLUnescape([s substringFromIndex:hash.location + 1]);
        s = [s substringToIndex:hash.location];
    }

    NSDictionary *q = nil;
    NSRange qm = [s rangeOfString:@"?"];
    if (qm.location != NSNotFound) {
        q = VLParseQuery([s substringFromIndex:qm.location + 1]);
        s = [s substringToIndex:qm.location];
    }

    NSRange at = [s rangeOfString:@"@" options:NSBackwardsSearch];
    if (at.location == NSNotFound) return nil;
    c.uuid = VLUnescape([s substringToIndex:at.location]);
    NSString *hostPort = [s substringFromIndex:at.location + 1];
    if ([hostPort hasSuffix:@"/"]) hostPort = [hostPort substringToIndex:hostPort.length - 1];

    if ([c.uuid rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) return nil;
    uint8_t probe[VL_UUID_LEN];
    if (VLParseUUID([c.uuid UTF8String], probe) != VLESSOk) return nil;

    NSRange colon = [hostPort rangeOfString:@":" options:NSBackwardsSearch];
    if (colon.location == NSNotFound) return nil;
    c.host = [hostPort substringToIndex:colon.location];
    if ([c.host hasPrefix:@"["] && [c.host hasSuffix:@"]"]) {
        c.host = [c.host substringWithRange:NSMakeRange(1, c.host.length - 2)];
    }
    struct in6_addr ipv6;
    if ([c.host rangeOfString:@":"].location != NSNotFound &&
        (![hostPort hasPrefix:@"["] || inet_pton(AF_INET6, [c.host UTF8String], &ipv6) != 1)) return nil;
    if ([c.host rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) return nil;
    if ([c.host rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@" /?#@[]\\\r\n\t"]].location != NSNotFound) return nil;
    NSString *portText = [hostPort substringFromIndex:colon.location + 1];
    if (!portText.length || [portText rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location != NSNotFound) return nil;
    NSScanner *portScanner = [NSScanner scannerWithString:portText];
    int port = 0;
    if (![portScanner scanInt:&port] || !portScanner.isAtEnd) return nil;
    if (!c.host.length || port <= 0 || port > 65535) return nil;
    c.port = (uint16_t)port;

    NSString *security = [[q objectForKey:@"security"] lowercaseString] ?: @"none";
    if ([security isEqualToString:@"reality"]) c.security = VLSecurityReality;
    else if ([security isEqualToString:@"tls"]) c.security = VLSecurityTLS;
    else if ([security isEqualToString:@"none"]) c.security = VLSecurityNone;
    else c.security = VLSecurityUnknown;

    NSString *type = [[q objectForKey:@"type"] lowercaseString] ?: @"tcp";
    if ([type isEqualToString:@"ws"]) c.transport = VLTransportWS;
    else if ([type isEqualToString:@"xhttp"] || [type isEqualToString:@"splithttp"]) c.transport = VLTransportXHTTP;
    else if ([type isEqualToString:@"grpc"]) c.transport = VLTransportGRPC;
    else if ([type isEqualToString:@"httpupgrade"]) c.transport = VLTransportHTTPUpgrade;
    else if ([type isEqualToString:@"tcp"] || [type isEqualToString:@"raw"]) c.transport = VLTransportTCP;
    else c.transport = VLTransportUnknown;

    NSString *serverName = [q objectForKey:@"sni"];
    if (!serverName.length) serverName = [q objectForKey:@"peer"];
    c.sni         = serverName.length ? serverName : c.host;
    c.flow        = [q objectForKey:@"flow"] ?: @"";
    c.encryption  = [q objectForKey:@"encryption"] ?: @"none";
    c.headerType  = [q objectForKey:@"headertype"] ?: @"none";
    c.path        = [q objectForKey:@"path"] ?: @"/";
    c.hostHeader  = [q objectForKey:@"host"] ?: @"";
    c.publicKey   = [q objectForKey:@"pbk"] ?: @"";
    c.shortID     = [q objectForKey:@"sid"] ?: @"";
    c.fingerprint = [q objectForKey:@"fp"] ?: @"chrome";
    NSString *alpn = [q objectForKey:@"alpn"];
    c.alpn = alpn.length ? [alpn componentsSeparatedByString:@","] : nil;
    NSString *insecure = [q objectForKey:@"allowinsecure"];
    c.allowInsecure = [insecure isEqualToString:@"1"] || [[insecure lowercaseString] isEqualToString:@"true"];
    if (q.count != 0) [c applyQuery:q defaultSecurity:security];

    if (!c.name.length) c.name = [NSString stringWithFormat:@"%@:%u", c.host, c.port];
    return c;
}

+ (NSArray *)linesFromText:(NSString *)text {
    return [self linesFromText:text skipped:NULL];
}

+ (NSArray *)linesFromText:(NSString *)text skipped:(NSString **)skipped {
    if (![text isKindOfClass:[NSString class]] || text.length > 4 * 1024 * 1024) return [NSArray array];
    NSString *body = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([body hasPrefix:@"\uFEFF"]) body = [body substringFromIndex:1];
    if ([body rangeOfString:@"://"].location == NSNotFound && body.length > 16) {
        NSData *decoded = VLDecodeBase64(body);
        NSString *inner = decoded ? [[[NSString alloc] initWithData:decoded encoding:NSUTF8StringEncoding] autorelease] : nil;
        if (inner.length) body = inner;
    }
    NSMutableArray *out = [NSMutableArray array];
    NSMutableDictionary *skippedReasons = [NSMutableDictionary dictionary];
    if ([body hasPrefix:@"["] || [body hasPrefix:@"{"]) {
        id json = OGCoreJSONObjectWithData([body dataUsingEncoding:NSUTF8StringEncoding], NULL);
        VLAddJSONLines(json, out);
        if (skipped) *skipped = nil;
        return out;
    }
    for (NSString *raw in [body componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *t = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!t.length || [t hasPrefix:@"#"] || [out containsObject:t]) continue;
        if ([VLESSConfig configFromURI:t] != nil) {
            [out addObject:t];
        } else if (skipped != NULL) {
            NSRange scheme = [t rangeOfString:@"://"];
            NSString *reason = scheme.location == NSNotFound
                ? @"неизвестный формат"
                : [[[t substringToIndex:scheme.location] lowercaseString] stringByAppendingString:@"://"];
            NSNumber *count = [skippedReasons objectForKey:reason];
            [skippedReasons setObject:[NSNumber numberWithInteger:(count ? count.integerValue : 0) + 1] forKey:reason];
        }
    }
    if (skipped != NULL) {
        if (skippedReasons.count == 0) {
            *skipped = nil;
        } else {
            NSUInteger total = 0;
            NSMutableArray *parts = [NSMutableArray array];
            for (NSString *reason in [[skippedReasons allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
                NSInteger count = [[skippedReasons objectForKey:reason] integerValue];
                total += (NSUInteger)count;
                if (parts.count < 4) [parts addObject:[NSString stringWithFormat:@"%@ %ld", reason, (long)count]];
            }
            *skipped = [NSString stringWithFormat:@"пропущено %ld: %@", (long)total,
                        [parts componentsJoinedByString:@", "]];
        }
    }
    return out;
}

- (void)applyQuery:(NSDictionary *)query defaultSecurity:(NSString *)defaultSecurity {
    NSString *security = [VLConfigStringValue([query objectForKey:@"security"]) lowercaseString];
    if (security.length == 0) security = @"";
    if (security.length) defaultSecurity = security;
    if ([defaultSecurity isEqualToString:@"reality"]) self.security = VLSecurityReality;
    else if ([defaultSecurity isEqualToString:@"tls"]) self.security = VLSecurityTLS;
    else if ([defaultSecurity isEqualToString:@"none"]) self.security = VLSecurityNone;
    else self.security = VLSecurityUnknown;
    NSString *type = [VLConfigStringValue([query objectForKey:@"type"]) lowercaseString] ?: @"tcp";
    if ([type isEqualToString:@"ws"]) self.transport = VLTransportWS;
    else if ([type isEqualToString:@"xhttp"] || [type isEqualToString:@"splithttp"]) self.transport = VLTransportXHTTP;
    else if ([type isEqualToString:@"grpc"]) self.transport = VLTransportGRPC;
    else if ([type isEqualToString:@"httpupgrade"]) self.transport = VLTransportHTTPUpgrade;
    else if ([type isEqualToString:@"tcp"] || [type isEqualToString:@"raw"]) self.transport = VLTransportTCP;
    else self.transport = VLTransportUnknown;

    NSString *sni = VLConfigStringValue([query objectForKey:@"sni"]);
    if (sni.length == 0) sni = VLConfigStringValue([query objectForKey:@"peer"]);
    if (sni.length == 0) sni = self.host;
    self.sni = sni;
    self.flow = VLConfigStringValue([query objectForKey:@"flow"]) ?: @"";
    self.packetEncoding = [VLConfigStringValue([query objectForKey:@"packetencoding"]) lowercaseString] ?: @"";
    self.encryption = VLConfigStringValue([query objectForKey:@"encryption"]) ?: @"none";
    self.headerType = VLConfigStringValue([query objectForKey:@"headertype"]) ?: @"none";
    self.path = VLConfigStringValue([query objectForKey:@"path"]) ?: @"/";
    self.earlyData = [[query objectForKey:@"ed"] integerValue];

    NSRange question = [self.path rangeOfString:@"?"];
    if (question.location != NSNotFound) {
        NSMutableArray *kept = [NSMutableArray array];
        for (NSString *part in [[self.path substringFromIndex:question.location + 1] componentsSeparatedByString:@"&"]) {
            if ([part hasPrefix:@"ed="]) {
                self.earlyData = [[part substringFromIndex:3] integerValue];
            } else if (part.length) {
                [kept addObject:part];
            }
        }
        NSString *head = [self.path substringToIndex:question.location];
        self.path = kept.count ? [NSString stringWithFormat:@"%@?%@", head, [kept componentsJoinedByString:@"&"]] : head;
    }
    if (self.earlyData < 0) self.earlyData = 0;

    NSString *earlyHeader = VLConfigStringValue([query objectForKey:@"eh"]);
    self.earlyDataHeader = earlyHeader.length ? earlyHeader : @"Sec-WebSocket-Protocol";
    int heartbeat = [[query objectForKey:@"heartbeatperiod"] integerValue];
    self.heartbeatPeriod = heartbeat > 0 ? heartbeat : 0;
    self.hostHeader = VLConfigStringValue([query objectForKey:@"host"]) ?: @"";
    self.publicKey = VLConfigStringValue([query objectForKey:@"pbk"]) ?: @"";
    self.shortID = VLConfigStringValue([query objectForKey:@"sid"]) ?: @"";
    self.fingerprint = VLConfigStringValue([query objectForKey:@"fp"]) ?: @"chrome";
    self.xrayVersion = VLConfigStringValue([query objectForKey:@"xver"]) ?: @"";
    NSString *alpn = VLConfigStringValue([query objectForKey:@"alpn"]);
    self.alpn = alpn.length ? [alpn componentsSeparatedByString:@","] : nil;
    id insecure = [query objectForKey:@"allowinsecure"];
    if (insecure == nil) insecure = [query objectForKey:@"insecure"];
    BOOL allowInsecure = NO;
    if ([insecure isKindOfClass:[NSString class]]) {
        allowInsecure = [insecure isEqualToString:@"1"] || [[insecure lowercaseString] isEqualToString:@"true"];
    } else if ([insecure isKindOfClass:[NSNumber class]]) {
        allowInsecure = [insecure boolValue];
    }
    self.allowInsecure = allowInsecure;
    self.serviceName = VLConfigStringValue([query objectForKey:@"servicename"]) ?: @"";
    self.authority = VLConfigStringValue([query objectForKey:@"authority"]) ?: @"";
    NSString *userAgent = VLConfigStringValue([query objectForKey:@"useragent"]);
    if (userAgent == nil) userAgent = VLConfigStringValue([query objectForKey:@"user_agent"]);
    self.grpcUserAgent = userAgent ?: @"";
    NSString *idleTimeout = VLConfigStringValue([query objectForKey:@"idletimeout"]);
    if (idleTimeout == nil) idleTimeout = VLConfigStringValue([query objectForKey:@"idle_timeout"]);
    self.grpcIdleTimeout = idleTimeout ? [idleTimeout integerValue] : 0;
    NSString *healthTimeout = VLConfigStringValue([query objectForKey:@"healthchecktimeout"]);
    if (healthTimeout == nil) healthTimeout = VLConfigStringValue([query objectForKey:@"health_check_timeout"]);
    self.grpcHealthCheckTimeout = healthTimeout ? [healthTimeout integerValue] : 0;
    NSString *initialWindow = VLConfigStringValue([query objectForKey:@"initialwindowssize"]);
    if (initialWindow == nil) initialWindow = VLConfigStringValue([query objectForKey:@"initial_windows_size"]);
    self.grpcInitialWindowSize = initialWindow ? [initialWindow integerValue] : 0;
    id permit = [query objectForKey:@"permitwithoutstream"];
    if (permit == nil) permit = [query objectForKey:@"permit_without_stream"];
    self.grpcPermitWithoutStream = [permit respondsToSelector:@selector(boolValue)] ? [permit boolValue] : NO;
    NSString *mode = VLConfigStringValue([query objectForKey:@"mode"]);
    self.mode = mode.length ? [mode lowercaseString] : @"";

    id extraValue = [query objectForKey:@"extra"];
    self.extraInvalid = NO;
    if ([extraValue isKindOfClass:[NSDictionary class]]) {
        self.extra = extraValue;
    } else if ([extraValue isKindOfClass:[NSString class]] && [extraValue length]) {
        id parsed = OGCoreJSONObjectWithData([extraValue dataUsingEncoding:NSUTF8StringEncoding], NULL);
        if ([parsed isKindOfClass:[NSDictionary class]]) self.extra = parsed;
        else { self.extra = nil; self.extraInvalid = YES; }
    }
}

- (BOOL)parseStandardURI:(NSString *)uri protocol:(int)protocol {
    NSString *scheme = nil, *userInfo = nil, *hostPort = nil, *path = nil, *name = nil;
    NSDictionary *query = nil;
    if (!VLConfigSplitURI(uri, &scheme, &userInfo, &hostPort, &path, &query, &name)) return NO;
    NSString *host = nil;
    uint16_t port = 0;
    if (!VLConfigParseHostPort(hostPort, &host, &port) || port == 0) return NO;
    if ((protocol == 0 || protocol == 2) && VLParseUUID([userInfo UTF8String], (uint8_t[16]){0}) != VLESSOk) return NO;
    if (protocol == 1 && userInfo.length == 0) return NO;
    [self setProtocol:protocol];
    [self setHost:host];
    [self setPort:port];
    [self setName:name.length ? name : [NSString stringWithFormat:@"%@:%u", host, (unsigned)port]];
    if (protocol == 0 || protocol == 2) [self setUuid:userInfo];
    else { [self setUsername:userInfo]; [self setPassword:userInfo]; [self setUuid:userInfo]; }
    [self applyQuery:query defaultSecurity:(protocol == 1 ? @"tls" : @"none")];
    if (path.length && [[query objectForKey:@"path"] length] == 0) self.path = path;
    return YES;
}

- (BOOL)parseVMessURI:(NSString *)uri {
    if (![uri isKindOfClass:[NSString class]]) return NO;
    NSString *s = [uri stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![[s lowercaseString] hasPrefix:@"vmess://"]) return NO;
    NSString *body = [s substringFromIndex:8];
    NSString *name = nil;
    NSRange hash = [body rangeOfString:@"#"];
    if (hash.location != NSNotFound) {
        name = VLConfigDecode([body substringFromIndex:hash.location + 1]);
        body = [body substringToIndex:hash.location];
    }
    if ([body rangeOfString:@"@"].location != NSNotFound || [body rangeOfString:@"?"].location != NSNotFound) {
        return [self parseStandardURI:uri protocol:2];
    }
    NSData *decoded = VLDecodeBase64(VLConfigDecode(body));
    if (!decoded) {
        decoded = VLDecodeBase64(body);
    }
    NSString *text = decoded ? [[[NSString alloc] initWithData:decoded encoding:NSUTF8StringEncoding] autorelease] : nil;
    if (!text || [text rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound)
        return [self parseStandardURI:uri protocol:2];
    id object = OGCoreJSONObjectWithData([text dataUsingEncoding:NSUTF8StringEncoding], NULL);
    if (![object isKindOfClass:[NSDictionary class]]) return [self parseStandardURI:uri protocol:2];
    NSDictionary *json = object;
    NSString *add = VLConfigStringValue([json objectForKey:@"add"]);
    NSString *portText = VLConfigStringValue([json objectForKey:@"port"]);
    NSString *uuid = VLConfigStringValue([json objectForKey:@"id"]);
    if (add.length == 0 || portText.length == 0 || uuid.length == 0) return NO;
    if ([uuid rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) return NO;
    if (VLParseUUID([uuid UTF8String], (uint8_t[16]){0}) != VLESSOk) return NO;
    NSString *host = add;
    if ([host hasPrefix:@"["] && [host hasSuffix:@"]"]) host = [host substringWithRange:NSMakeRange(1, host.length - 2)];
    NSInteger portValue = [portText integerValue];
    if (portValue < 1 || portValue > 65535) return NO;

    NSString *net = [VLConfigStringValue([json objectForKey:@"net"]) lowercaseString];
    if ([net length] == 0) net = @"tcp";
    NSString *type = VLConfigStringValue([json objectForKey:@"type"]) ?: @"";
    NSString *path = VLConfigStringValue([json objectForKey:@"path"]);
    NSString *hostHeader = VLConfigStringValue([json objectForKey:@"host"]) ?: @"";
    NSMutableDictionary *query = [NSMutableDictionary dictionary];
    [query setObject:net forKey:@"type"];
    NSString *tls = [VLConfigStringValue([json objectForKey:@"tls"]) lowercaseString];
    if (tls.length) [query setObject:tls forKey:@"security"];
    if ([net isEqualToString:@"grpc"]) {
        if (path.length) [query setObject:path forKey:@"servicename"];
        if (hostHeader.length) [query setObject:hostHeader forKey:@"authority"];
        if ([type isEqualToString:@"multi"]) [query setObject:@"multi" forKey:@"mode"];
    } else {
        if (path.length) [query setObject:path forKey:@"path"];
        if (hostHeader.length) [query setObject:hostHeader forKey:@"host"];
        if ([net isEqualToString:@"tcp"] || [net isEqualToString:@"raw"]) {
            if (type.length) [query setObject:type forKey:@"headertype"];
        } else if ([net isEqualToString:@"xhttp"] || [net isEqualToString:@"splithttp"]) {
            if (type.length) [query setObject:type forKey:@"mode"];
            id extra = [json objectForKey:@"extra"];
            if ([extra isKindOfClass:[NSDictionary class]]) {
                NSData *data = OGCoreJSONDataWithObject(extra, NULL);
                NSString *extraString = data ? [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease] : nil;
                if (extraString.length) [query setObject:extraString forKey:@"extra"];
            } else if ([extra isKindOfClass:[NSString class]] && [extra length]) {
                [query setObject:extra forKey:@"extra"];
            }
        }
    }
    NSDictionary *mapping = [NSDictionary dictionaryWithObjectsAndKeys:
        @"sni", @"sni", @"alpn", @"alpn", @"fp", @"fp", @"pbk", @"pbk",
        @"sid", @"sid", @"allowinsecure", @"allowInsecure", @"insecure", @"insecure", nil];
    for (NSString *key in mapping) {
        NSString *value = VLConfigStringValue([json objectForKey:key]);
        if (value.length) [query setObject:value forKey:[mapping objectForKey:key]];
    }
    [self setProtocol:2];
    [self setHost:host];
    [self setPort:(uint16_t)portValue];
    NSString *ps = VLConfigStringValue([json objectForKey:@"ps"]);
    [self setName:ps.length ? ps : (name.length ? name : [NSString stringWithFormat:@"%@:%ld", host, (long)portValue])];
    [self applyQuery:query defaultSecurity:@"none"];
    [self setUuid:uuid];
    NSString *scy = [VLConfigStringValue([json objectForKey:@"scy"]) lowercaseString];
    [self setMethod:scy.length ? scy : @"auto"];
    NSString *aid = VLConfigStringValue([json objectForKey:@"aid"]);
    if ([json objectForKey:@"aid"] == nil) aid = @"0";
    [self setAlterID:[aid integerValue]];
    [self setEncryption:@"none"];
    return YES;
}

- (BOOL)parseShadowsocksURI:(NSString *)uri {
    NSString *scheme = nil, *userInfo = nil, *hostPort = nil, *path = nil, *name = nil;
    NSDictionary *query = nil;
    if (!VLConfigSplitURI(uri, &scheme, &userInfo, &hostPort, &path, &query, &name)) return NO;
    if (userInfo.length == 0) {
        NSData *data = VLDecodeBase64(VLConfigDecode(hostPort));
        NSString *inner = data ? [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease] : nil;
        if (inner.length && [inner rangeOfString:@"@"].location != NSNotFound) {
            NSRange at = [inner rangeOfString:@"@" options:NSBackwardsSearch];
            userInfo = [inner substringToIndex:at.location];
            hostPort = [inner substringFromIndex:at.location + 1];
        }
    }
    if (userInfo.length == 0) return NO;
    NSString *credentials = VLConfigDecode(userInfo);
    if ([credentials rangeOfString:@":"].location == NSNotFound) {
        NSData *data = VLDecodeBase64(credentials);
        NSString *decoded = data ? [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease] : nil;
        if (decoded.length) credentials = decoded;
    }
    NSRange colon = [credentials rangeOfString:@":"];
    if (colon.location == NSNotFound) return NO;
    NSString *method = [[credentials substringToIndex:colon.location] lowercaseString];
    NSString *password = [credentials substringFromIndex:colon.location + 1];
    NSString *host = nil;
    uint16_t port = 0;
    if (!VLConfigParseHostPort(hostPort, &host, &port) || port == 0) return NO;

    NSMutableDictionary *options = [NSMutableDictionary dictionaryWithDictionary:query];
    NSString *pluginText = VLConfigStringValue([options objectForKey:@"plugin"]);
    [options removeObjectForKey:@"plugin"];
    NSString *pluginName = @"";
    if (pluginText.length) {
        pluginName = pluginText;
        NSArray *parts = [pluginText componentsSeparatedByString:@";"];
        NSString *identifier = [[parts objectAtIndex:0] lowercaseString];
        if ([identifier isEqualToString:@"v2ray-plugin"] || [identifier isEqualToString:@"xray-plugin"]) {
            NSMutableDictionary *plugin = [NSMutableDictionary dictionary];
            for (NSUInteger i = 1; i < parts.count; i++) {
                NSString *part = [parts objectAtIndex:i];
                NSRange eq = [part rangeOfString:@"="];
                if (eq.location == NSNotFound) [plugin setObject:@"1" forKey:[part lowercaseString]];
                else [plugin setObject:[part substringFromIndex:eq.location + 1]
                                forKey:[[part substringToIndex:eq.location] lowercaseString]];
            }
            NSString *mode = [[plugin objectForKey:@"mode"] ?: @"websocket" lowercaseString];
            if ([mode isEqualToString:@"websocket"]) {
                [options setObject:@"ws" forKey:@"type"];
                if ([plugin objectForKey:@"tls"] != nil) [options setObject:@"tls" forKey:@"security"];
                NSString *hostValue = [plugin objectForKey:@"host"];
                if ([hostValue length]) {
                    [options setObject:hostValue forKey:@"host"];
                    if ([[options objectForKey:@"sni"] length] == 0) [options setObject:hostValue forKey:@"sni"];
                }
                NSString *pathValue = [plugin objectForKey:@"path"];
                if ([pathValue length]) [options setObject:pathValue forKey:@"path"];
            }
        }
    }
    [self setProtocol:3];
    [self setHost:host];
    [self setPort:port];
    [self setName:name.length ? name : [NSString stringWithFormat:@"%@:%u", host, (unsigned)port]];
    [self applyQuery:options defaultSecurity:@"none"];
    [self setMethod:method];
    [self setPassword:password];
    [self setPlugin:pluginName];
    return YES;
}

- (BOOL)parseHysteriaURI:(NSString *)uri {
    NSString *scheme = nil, *userInfo = nil, *hostPort = nil, *path = nil, *name = nil;
    NSDictionary *query = nil;
    if (!VLConfigSplitURI(uri, &scheme, &userInfo, &hostPort, &path, &query, &name)) return NO;
    NSString *host = nil;
    NSString *portText = nil;
    if ([hostPort hasPrefix:@"["]) {
        NSRange close = [hostPort rangeOfString:@"]"];
        if (close.location == NSNotFound || close.location + 1 >= hostPort.length) return NO;
        host = [hostPort substringWithRange:NSMakeRange(1, close.location - 1)];
        if ([hostPort characterAtIndex:close.location + 1] != ':') return NO;
        portText = [hostPort substringFromIndex:close.location + 2];
    } else {
        NSRange colon = [hostPort rangeOfString:@":" options:NSBackwardsSearch];
        if (colon.location == NSNotFound) return NO;
        host = [hostPort substringToIndex:colon.location];
        portText = [hostPort substringFromIndex:colon.location + 1];
    }
    if (host.length == 0 || portText.length == 0) return NO;
    NSUInteger digits = 0;
    while (digits < portText.length) {
        unichar c = [portText characterAtIndex:digits];
        if (c < '0' || c > '9') break;
        digits++;
    }
    if (digits == 0) return NO;
    NSInteger portValue = [[portText substringToIndex:digits] integerValue];
    if (portValue < 1 || portValue > 65535) return NO;
    NSString *portList = digits < portText.length ? portText : nil;

    NSString *password = VLConfigDecode(userInfo);
    if (password.length == 0) password = VLConfigDecode(VLConfigStringValue([query objectForKey:@"auth"])) ?: @"";
    NSString *method = [VLConfigStringValue([query objectForKey:@"obfs"]) lowercaseString] ?: @"";
    NSString *obfsPassword = VLConfigStringValue([query objectForKey:@"obfs-password"]) ?: @"";
    NSString *pin = [[VLConfigStringValue([query objectForKey:@"pinsha256"]) stringByReplacingOccurrencesOfString:@":" withString:@""] lowercaseString] ?: @"";
    NSString *hopPorts = VLConfigStringValue([query objectForKey:@"mport"]);
    if (hopPorts.length == 0) hopPorts = portList ?: @"";
    NSInteger hopInterval = [[query objectForKey:@"hopinterval"] integerValue];

    [self setProtocol:7];
    [self setHost:host];
    [self setPort:(uint16_t)portValue];
    [self setName:name.length ? name : [NSString stringWithFormat:@"%@:%ld", host, (long)portValue]];
    [self applyQuery:query defaultSecurity:@"tls"];
    [self setPassword:password];
    [self setMethod:method];
    [self setObfsPassword:obfsPassword];
    [self setPinnedCertificate:pin];
    [self setHopPorts:hopPorts];
    [self setHopInterval:(int)hopInterval];
    return YES;
}

- (BOOL)parseWireGuardURI:(NSString *)uri {
    NSString *scheme = nil, *userInfo = nil, *hostPort = nil, *path = nil, *name = nil;
    NSDictionary *query = nil;
    if (!VLConfigSplitURI(uri, &scheme, &userInfo, &hostPort, &path, &query, &name)) return NO;
    NSString *privateKey = VLConfigDecode(userInfo);
    if (privateKey.length == 0) privateKey = VLConfigStringValue([query objectForKey:@"privatekey"]);
    if (privateKey.length == 0) return NO;
    NSString *host = nil;
    uint16_t port = 0;
    if (!VLConfigParseHostPort(hostPort, &host, &port) || port == 0) return NO;
    NSArray *keys = [NSArray arrayWithObjects:@"address", @"dns", @"mtu", @"jc", @"jmin", @"jmax",
                     @"s1", @"s2", @"s3", @"s4", @"h1", @"h2", @"h3", @"h4",
                     @"i1", @"i2", @"i3", @"i4", @"i5", @"publickey", @"presharedkey", @"reserved", nil];
    NSMutableDictionary *wireGuard = [NSMutableDictionary dictionary];
    for (NSString *key in keys) {
        NSString *value = VLConfigStringValue([query objectForKey:key]);
        if (value.length) [wireGuard setObject:value forKey:key];
    }
    if ([wireGuard objectForKey:@"publickey"] == nil) {
        NSString *peer = VLConfigStringValue([query objectForKey:@"peerpublickey"]);
        if (peer.length) [wireGuard setObject:peer forKey:@"publickey"];
    }
    [self setProtocol:6];
    [self setHost:host];
    [self setPort:port];
    [self setName:name.length ? name : [NSString stringWithFormat:@"%@:%u", host, (unsigned)port]];
    [self applyQuery:query defaultSecurity:@"none"];
    [self setPassword:privateKey];
    [self setWireGuard:wireGuard];
    return YES;
}

- (BOOL)parseProxyURI:(NSString *)uri protocol:(int)protocol secure:(BOOL)secure {
    NSString *scheme = nil, *userInfo = nil, *hostPort = nil, *path = nil, *name = nil;
    NSDictionary *query = nil;
    if (!VLConfigSplitURI(uri, &scheme, &userInfo, &hostPort, &path, &query, &name)) return NO;
    if (protocol == 5 && path.length && ![path hasSuffix:@"/"]) return NO;
    NSString *host = nil;
    uint16_t port = 0;
    if (!VLConfigParseHostPort(hostPort, &host, &port) || port == 0) return NO;
    NSString *username = @"";
    NSString *password = @"";
    if (userInfo.length) {
        NSString *credentials = VLConfigDecode(userInfo);
        if ([credentials rangeOfString:@":"].location == NSNotFound) {
            NSData *data = VLDecodeBase64(credentials);
            NSString *decoded = data ? [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease] : nil;
            if (decoded.length) credentials = decoded;
        }
        NSRange colon = [credentials rangeOfString:@":"];
        if (colon.location == NSNotFound) username = credentials;
        else {
            username = [credentials substringToIndex:colon.location];
            password = [credentials substringFromIndex:colon.location + 1];
        }
    }
    [self setProtocol:protocol];
    [self setHost:host];
    [self setPort:port];
    [self setName:name.length ? name : [NSString stringWithFormat:@"%@:%u", host, (unsigned)port]];
    [self applyQuery:query defaultSecurity:(secure ? @"tls" : @"none")];
    [self setUsername:username];
    [self setPassword:password];
    return YES;
}

- (NSArray *)hopPortRanges {
    if (self.hopPorts.length == 0) return [NSArray array];
    NSMutableArray *ranges = [NSMutableArray array];
    NSCharacterSet *digits = [NSCharacterSet decimalDigitCharacterSet];
    NSCharacterSet *notDigits = [digits invertedSet];
    for (NSString *raw in [self.hopPorts componentsSeparatedByString:@","]) {
        NSString *part = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        NSArray *components = [part componentsSeparatedByString:@"-"];
        if (components.count == 0 || components.count > 2) return nil;
        for (NSString *component in components) {
            if (component.length == 0 || component.length > 5) return nil;
            if ([component rangeOfCharacterFromSet:notDigits].location != NSNotFound) return nil;
        }
        NSInteger first = [[components objectAtIndex:0] integerValue];
        NSInteger last = [[components lastObject] integerValue];
        if (first < 1 || last >= 65536 || first > last) return nil;
        [ranges addObject:[NSArray arrayWithObjects:[NSNumber numberWithInteger:first],
                           [NSNumber numberWithInteger:last], nil]];
    }
    if (ranges.count >= 17) return nil;
    return ranges;
}

- (BOOL)usesAmnezia {
    NSArray *keys = [NSArray arrayWithObjects:@"jc", @"s1", @"s2", @"s3", @"s4", @"h1", @"i1", nil];
    for (NSString *key in keys) if ([self.wireGuard objectForKey:key] != nil) return YES;
    return NO;
}

- (NSString *)transportTag {
    switch (self.transport) {
        case VLTransportWS: return @"WS";
        case VLTransportXHTTP: return @"XHTTP";
        case VLTransportGRPC: return @"gRPC";
        case VLTransportHTTPUpgrade: return @"HTTPUpgrade";
        default: return @"TCP";
    }
}

- (NSString *)tags {
    NSMutableArray *tags = [NSMutableArray array];
    switch (self.protocol) {
        case 3: {
            [tags addObject:@"Shadowsocks"];
            if (self.transport != VLTransportTCP) [tags addObject:[self transportTag]];
            if (self.security == VLSecurityReality) [tags addObject:@"Reality"];
            else if (self.security == VLSecurityTLS) [tags addObject:@"TLS"];
            if (self.method.length) [tags addObject:self.method];
            if (self.plugin.length) {
                NSString *first = [[self.plugin componentsSeparatedByString:@";"] objectAtIndex:0];
                if (first.length) [tags addObject:first];
            }
            break;
        }
        case 4: [tags addObject:@"SOCKS5"]; break;
        case 5: [tags addObject:(self.security == VLSecurityTLS ? @"HTTPS" : @"HTTP")]; break;
        case 6:
            [tags addObject:(self.usesAmnezia ? @"AmneziaWG" : @"WireGuard")];
            [tags addObject:@"UDP"];
            break;
        case 7:
            [tags addObject:@"Hysteria2"];
            [tags addObject:@"QUIC"];
            if (self.method.length) [tags addObject:@"Salamander"];
            if (self.hopPorts.length) [tags addObject:@"Hopping"];
            break;
        default: {
            NSString *name = self.protocol == 1 ? @"Trojan" : (self.protocol == 2 ? @"VMess" : @"VLESS");
            [tags addObject:name];
            [tags addObject:[self transportTag]];
            if (self.security == VLSecurityReality) [tags addObject:@"Reality"];
            else if (self.security == VLSecurityTLS) [tags addObject:@"TLS"];
            if (self.flow.length && [self.flow rangeOfString:@"vision"].location != NSNotFound) [tags addObject:@"Vision"];
            if (self.protocol == 0 && !VLConfigEncryptionIsPlain(self.encryption)) [tags addObject:@"ML-KEM"];
            break;
        }
    }
    return [tags componentsJoinedByString:@" · "];
}

- (NSString *)connectionIdentity {
    NSMutableString *extraString = [NSMutableString string];
    if (self.extra.count) {
        NSData *data = OGCoreJSONDataWithObject(self.extra, NULL);
        if (data) {
            NSString *text = [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease];
            if (text.length) [extraString appendString:text];
        }
    }
    return [NSString stringWithFormat:@"%d|%@|%u|%d|%d|%@|%@|%@|%@|%@|%d|%@|%@|%@|%@|%@|%@|%@",
            self.protocol, self.host, self.port, (int)self.security, (int)self.transport,
            self.sni ?: @"", self.fingerprint ?: @"", [self.alpn componentsJoinedByString:@","] ?: @"",
            self.publicKey ?: @"", self.shortID ?: @"", self.allowInsecure, self.path ?: @"",
            self.hostHeader ?: @"", self.serviceName ?: @"", self.authority ?: @"", self.mode ?: @"",
            self.grpcUserAgent ?: @"", extraString ?: @""];
}

- (BOOL)usesHTTPTransport {
    return self.transport == VLTransportGRPC || self.transport == VLTransportXHTTP;
}

- (VLESSConfig *)downloadConfig {
    if (self.transport != VLTransportXHTTP) return nil;
    NSDictionary *settings = [self.extra objectForKey:@"downloadSettings"];
    if (![settings isKindOfClass:[NSDictionary class]]) return nil;
    NSMutableDictionary *query = [NSMutableDictionary dictionaryWithDictionary:settings];
    if ([query objectForKey:@"network"] == nil && [query objectForKey:@"type"] == nil)
        [query setObject:@"xhttp" forKey:@"type"];
    if ([query objectForKey:@"path"] == nil) [query setObject:(self.path ?: @"/") forKey:@"path"];
    if ([query objectForKey:@"extra"] == nil) {
        NSMutableDictionary *rest = [NSMutableDictionary dictionaryWithDictionary:self.extra];
        [rest removeObjectForKey:@"downloadSettings"];
        if (rest.count) {
            NSData *data = OGCoreJSONDataWithObject(rest, NULL);
            NSString *text = data ? [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease] : nil;
            if (text.length) [query setObject:text forKey:@"extra"];
        }
    }
    NSString *host = VLConfigStringValue([settings objectForKey:@"address"]);
    if (host.length == 0) host = self.host;
    NSString *portText = VLConfigStringValue([settings objectForKey:@"port"]);
    uint16_t port = self.port;
    if (portText.length) {
        NSInteger value = [portText integerValue];
        if (value < 1 || value > 65535) return nil;
        port = (uint16_t)value;
    }
    if (host.length == 0 || port == 0) return nil;
    VLESSConfig *config = [[[VLESSConfig alloc] init] autorelease];
    [config setProtocol:self.protocol];
    [config setName:self.name];
    [config setUuid:self.uuid];
    [config setHost:host];
    [config setPort:port];
    [config applyQuery:query defaultSecurity:@"none"];
    [config setMode:self.mode];
    return config;
}

- (int)resolvedXHTTPMode {
    if ([self.mode isEqualToString:@"stream-one"]) return 2;
    if ([self.mode isEqualToString:@"stream-up"]) return 1;
    if ([self.mode isEqualToString:@"packet-up"]) return 0;
    if (self.security == VLSecurityReality) {
        id download = [self.extra objectForKey:@"downloadSettings"];
        return download != nil ? 1 : 2;
    }
    return 0;
}

- (BOOL)fillTransportOptions:(VLTransportOptions *)options {
    int kind = self.transport == VLTransportGRPC ? 1 : 2;
    VLTransportDefaultOptions(options, kind);
    options->var1 = self.security != VLSecurityNone;
    if (self.transport == VLTransportGRPC) {
        NSString *authority = self.authority.length ? self.authority : self.sni;
        const char *authorityBytes = [authority UTF8String] ?: "";
        if (strlen(authorityBytes) > 255) return NO;
        strlcpy(options->var3, authorityBytes, sizeof(options->var3));
        NSString *agent = self.grpcUserAgent;
        NSString *lowerAgent = [agent lowercaseString];
        if (lowerAgent.length == 0 || [lowerAgent isEqualToString:@"chrome"] ||
            [lowerAgent isEqualToString:@"firefox"] || [lowerAgent isEqualToString:@"edge"]) {
            options->var6[0] = '\0';
            strlcpy(options->var6, VLTransportUserAgent([lowerAgent UTF8String] ?: ""), sizeof(options->var6));
        } else if ([lowerAgent isEqualToString:@"golang"]) {
            strlcpy(options->var6, "grpc-go/1.79.1", sizeof(options->var6));
        } else {
            const char *agentBytes = [agent UTF8String];
            if (agentBytes == NULL || strlen(agentBytes) > 511) return NO;
            strlcpy(options->var6, agentBytes, sizeof(options->var6));
        }
        int idle = self.grpcIdleTimeout;
        if (idle >= 1) options->var31 = idle < 10 ? 10 : (idle > 86400 ? 86400 : idle);
        int health = self.grpcHealthCheckTimeout;
        if (health >= 1) options->var32 = health > 3600 ? 3600 : health;
        int window = self.grpcInitialWindowSize;
        if (window <= 0) options->var33 = 0;
        else options->var33 = (unsigned int)(window < 65535 ? 65535 : window);
        options->var34.var5 = options->var31;
        options->var34.var6 = options->var32;
        options->var34.var7 = self.grpcPermitWithoutStream;
        options->var34.var8 = options->var33;
        return VLTransportGRPCPath([self.serviceName UTF8String] ?: "",
                                   [self.mode isEqualToString:@"multi"],
                                   options->var10, sizeof(options->var10));
    }
    NSString *hostHeader = self.hostHeader.length ? self.hostHeader : self.sni;
    const char *hostBytes = [hostHeader UTF8String] ?: "";
    if (strlen(hostBytes) > 255) return NO;
    strlcpy(options->var3, hostBytes, sizeof(options->var3));
    NSString *path = self.path ?: @"/";
    NSRange question = [path rangeOfString:@"?"];
    NSString *pathPart = path;
    NSString *queryPart = @"";
    if (question.location != NSNotFound) {
        pathPart = [path substringToIndex:question.location];
        queryPart = [path substringFromIndex:question.location + 1];
    }
    const char *pathBytes = [pathPart UTF8String] ?: "";
    const char *queryBytes = [queryPart UTF8String] ?: "";
    if (strlen(pathBytes) >= 1024 || strlen(queryBytes) >= 1024) return NO;
    strlcpy(options->var4, pathBytes, sizeof(options->var4));
    strlcpy(options->var5, queryBytes, sizeof(options->var5));
    options->var11 = [self resolvedXHTTPMode];

    NSDictionary *extra = self.extra;
    if (extra != nil) {
        int first = 0, second = 0;
        id padding = [extra objectForKey:@"xPaddingBytes"];
        if (!VLConfigParseIntPair(padding, &first, &second) || first < 1) return NO;
        options->var12.var0 = first;
        options->var12.var1 = second;
        id obfs = [extra objectForKey:@"xPaddingObfsMode"];
        options->var13 = [obfs respondsToSelector:@selector(boolValue)] ? [obfs boolValue] : 0;
        NSString *key = VLConfigStringValue([extra objectForKey:@"xPaddingKey"]);
        if (key.length) {
            const char *bytes = [key UTF8String];
            if (bytes == NULL || strlen(bytes) > 63) return NO;
            strlcpy(options->var15, bytes, sizeof(options->var15));
        }
        NSString *header = VLConfigStringValue([extra objectForKey:@"xPaddingHeader"]);
        if (header.length) {
            const char *bytes = [header UTF8String];
            if (bytes == NULL || strlen(bytes) > 63) return NO;
            strlcpy(options->var16, bytes, sizeof(options->var16));
        }
        if (!VLConfigPlacement([extra objectForKey:@"xPaddingPlacement"], &options->var14)) return NO;
        id method = [extra objectForKey:@"xPaddingMethod"];
        if (method != nil && ![method isEqual:@"repeat-x"] && ![method isEqual:@"tokenish"]) return NO;
        options->var17 = [method isEqual:@"tokenish"];
        id noGRPCHeader = [extra objectForKey:@"noGRPCHeader"];
        options->var18 = [noGRPCHeader respondsToSelector:@selector(boolValue)] ? [noGRPCHeader boolValue] : 0;
        id scMax = [extra objectForKey:@"scMaxEachPostBytes"];
        if (!VLConfigParseIntPair(scMax, &first, &second) || second < 1) return NO;
        options->var19.var0 = first;
        options->var19.var1 = second;
        NSString *upload = VLConfigStringValue([extra objectForKey:@"uplinkHTTPMethod"]);
        if (upload != nil) {
            NSString *upper = [upload uppercaseString];
            const char *bytes = [upper UTF8String];
            if (bytes == NULL || strlen(bytes) > 15) return NO;
            strlcpy(options->var20, bytes, sizeof(options->var20));
        }
        if (!VLConfigPlacement([extra objectForKey:@"sessionIDPlacement"], &options->var21)) return NO;
        if (!VLConfigPlacement([extra objectForKey:@"seqPlacement"], &options->var25)) return NO;
        if (!VLConfigPlacement([extra objectForKey:@"uplinkDataPlacement"], &options->var27)) return NO;
        if (options->var21 == 4 || options->var25 == 4 || options->var27 < 2 || options->var27 > 3)
            if (options->var11 != 0) return NO;
        strlcpy(options->var22, options->var21 == 2 ? "X-Session" : "x_session", sizeof(options->var22));
        strlcpy(options->var26, options->var25 == 2 ? "X-Seq" : "x_seq", sizeof(options->var26));
        strlcpy(options->var28, options->var27 == 3 ? "x_data" : "X-Data", sizeof(options->var28));
        NSString *sessionKey = VLConfigStringValue([extra objectForKey:@"sessionIDKey"]);
        if (sessionKey.length) {
            const char *bytes = [sessionKey UTF8String];
            if (bytes == NULL || strlen(bytes) > 63) return NO;
            strlcpy(options->var22, bytes, sizeof(options->var22));
        }
        NSString *seqKey = VLConfigStringValue([extra objectForKey:@"seqKey"]);
        if (seqKey.length) {
            const char *bytes = [seqKey UTF8String];
            if (bytes == NULL || strlen(bytes) > 63) return NO;
            strlcpy(options->var26, bytes, sizeof(options->var26));
        }
        NSString *dataKey = VLConfigStringValue([extra objectForKey:@"uplinkDataKey"]);
        if (dataKey.length) {
            const char *bytes = [dataKey UTF8String];
            if (bytes == NULL || strlen(bytes) > 63) return NO;
            strlcpy(options->var28, bytes, sizeof(options->var28));
        }
        options->var29.var0 = options->var27 == 3 ? 2048 : 3000;
        options->var29.var1 = options->var27 == 3 ? 3072 : 4000;
        if (!VLConfigParseIntPair([extra objectForKey:@"uplinkChunkSize"], &first, &second)) return NO;
        if (first > 0) options->var29.var0 = first;
        if (second > 0) options->var29.var1 = second;
        if (!VLConfigParseIntPair([extra objectForKey:@"scMinPostsIntervalMs"], &first, &second)) return NO;
        if (first >= 0 && second >= 1 && second <= 60000) {
            options->var30.var0 = first;
            options->var30.var1 = second;
        }
        id xmux = [extra objectForKey:@"xmux"];
        if ([xmux isKindOfClass:[NSDictionary class]]) {
            NSDictionary *mux = xmux;
            options->var31 = [[mux objectForKey:@"hKeepAlivePeriod"] integerValue] > 0
                ? MIN([[mux objectForKey:@"hKeepAlivePeriod"] integerValue], 86400) : 0;
            if ([[mux objectForKey:@"maxConcurrency"] respondsToSelector:@selector(integerValue)]) {
                int maxConcurrency = [[mux objectForKey:@"maxConcurrency"] integerValue];
                int maxConnections = [[mux objectForKey:@"maxConnections"] integerValue];
                if (maxConcurrency >= 0 && maxConnections >= 0) {
                    options->var34.var0.var0 = maxConcurrency;
                    options->var34.var1.var0 = maxConnections;
                }
            }
            if ([[mux objectForKey:@"cMaxReuseTimes"] respondsToSelector:@selector(integerValue)]) {
                options->var34.var2.var0 = [[mux objectForKey:@"cMaxReuseTimes"] integerValue];
            }
            if ([[mux objectForKey:@"hMaxRequestTimes"] respondsToSelector:@selector(integerValue)]) {
                options->var34.var3.var0 = [[mux objectForKey:@"hMaxRequestTimes"] integerValue];
            }
            if ([[mux objectForKey:@"hMaxReusableSecs"] respondsToSelector:@selector(integerValue)]) {
                options->var34.var4.var0 = [[mux objectForKey:@"hMaxReusableSecs"] integerValue];
            }
        }
        NSString *table = VLConfigStringValue([extra objectForKey:@"sessionIDTable"]);
        if (table.length) {
            NSDictionary *tables = [NSDictionary dictionaryWithObjectsAndKeys:
                @"ABCDEFGHIJKLMNOPQRSTUVWXYZ", @"ALPHABET",
                @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", @"Alphabet",
                @"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ", @"BASE36",
                @"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", @"Base62",
                @"0123456789ABCDEF", @"HEX", @"abcdefghijklmnopqrstuvwxyz", @"alphabet",
                @"0123456789abcdefghijklmnopqrstuvwxyz", @"base36",
                @"0123456789abcdef", @"hex", @"0123456789", @"number", nil];
            NSString *mapped = [tables objectForKey:table] ?: table;
            const char *bytes = [mapped UTF8String];
            if (bytes != NULL && strlen(bytes) <= 127) strlcpy(options->var23, bytes, sizeof(options->var23));
        }
        if (!VLConfigParseIntPair([extra objectForKey:@"sessionIDLength"], &first, &second)) return NO;
        options->var24.var0 = first;
        options->var24.var1 = second;
    }
    id headers = [extra objectForKey:@"headers"];
    if ([headers isKindOfClass:[NSDictionary class]]) {
        for (id key in headers) {
            id value = [headers objectForKey:key];
            if (![key isKindOfClass:[NSString class]] || ![value isKindOfClass:[NSString class]]) return NO;
            NSString *lower = [(NSString *)key lowercaseString];
            if ([lower isEqualToString:@"host"]) return NO;
            if (options->var9 >= 16) return NO;
            if ([key rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@" :\r\n"]].location != NSNotFound) return NO;
            if ([value rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"\r\n"]].location != NSNotFound) return NO;
            const char *keyBytes = [(NSString *)key UTF8String];
            const char *valueBytes = [(NSString *)value UTF8String];
            if (keyBytes == NULL || strlen(keyBytes) > 63 || valueBytes == NULL || strlen(valueBytes) > 511) return NO;
            strlcpy(options->var7[options->var9], keyBytes, 64);
            strlcpy(options->var8[options->var9], valueBytes, 512);
            options->var9 += 1;
        }
    }
    return YES;
}

- (BOOL)fillCodecOptions:(VLICodecOptions *)options {
    memset(options, 0, sizeof(*options));
    const char *password = [self.password UTF8String] ?: "";
    if (strlen(password) > 511) return NO;
    strlcpy(options->var1, password, sizeof(options->var1));
    if (self.protocol == 1) {
        options->var0 = 1;
        return YES;
    }
    if (self.protocol == 3) {
        options->var0 = 2;
        const char *method = [self.method UTF8String] ?: "";
        int code = 0;
        if (!OGShadowsocksMethodFromName(method, &code)) return NO;
        options->var2 = code;
        return OGShadowsocksValidateOptions(options) != 0;
    }
    if (self.protocol == 2) {
        options->var0 = 3;
        NSString *method = self.method.length ? self.method : @"auto";
        if ([method isEqualToString:@"chacha20-poly1305"] || [method isEqualToString:@"chacha20-ietf-poly1305"])
            options->var4 = 4;
        else if ([method isEqualToString:@"aes-128-gcm"] || [method isEqualToString:@"auto"])
            options->var4 = 3;
        else if ([method isEqualToString:@"none"]) options->var4 = 5;
        else if ([method isEqualToString:@"zero"]) options->var4 = 6;
        else return NO;
        return VLParseUUID([self.uuid UTF8String], options->var3) == VLESSOk;
    }
    return NO;
}

- (BOOL)supportsDatagrams {
    if (self.protocol == 3) return self.transport == VLTransportTCP && self.security == VLSecurityNone;
    if (self.protocol == 2) return ![self.method isEqualToString:@"zero"];
    return self.protocol != 5;
}

- (BOOL)usesVision {
    return self.protocol == 0 && ([self.flow isEqualToString:@"xtls-rprx-vision"] ||
                                  [self.flow isEqualToString:@"xtls-rprx-vision-udp443"]);
}

- (BOOL)carriesConeDatagramsToPort:(uint16_t)port {
    if (self.protocol != 0) return NO;
    if ([self.packetEncoding isEqualToString:@"none"] || [self.packetEncoding isEqualToString:@"packetaddr"]) return NO;
    if ([self usesVision]) return YES;
    if ([self.packetEncoding isEqualToString:@"xudp"]) return YES;
    return port == 53 || port == 443;
}

- (id)wireGuardConfig {
    if (self.protocol != 6) return nil;
    NSDictionary *wireGuard = self.wireGuard;
    NSMutableString *text = [NSMutableString string];
    id reserved = [wireGuard objectForKey:@"reserved"];
    if (reserved != nil) {
        NSArray *parts = [reserved componentsSeparatedByString:@","];
        if (parts.count == 3) {
            uint8_t bytes[3];
            bytes[0] = (uint8_t)[[parts objectAtIndex:0] intValue];
            bytes[1] = (uint8_t)[[parts objectAtIndex:1] intValue];
            bytes[2] = (uint8_t)[[parts objectAtIndex:2] intValue];
            NSData *data = [NSData dataWithBytes:bytes length:3];
            reserved = [AWGCrypto base64Encode:data];
        }
        if ([reserved length]) [text appendFormat:@"# ClientID = %@\n", reserved];
    }
    [text appendFormat:@"[Interface]\nPrivateKey = %@\n", self.password ?: @""];
    NSArray *keys = [NSArray arrayWithObjects:@"address", @"dns", @"mtu", @"jc", @"jmin", @"jmax",
                     @"s1", @"s2", @"s3", @"s4", @"h1", @"h2", @"h3", @"h4",
                     @"i1", @"i2", @"i3", @"i4", @"i5", nil];
    for (NSString *key in keys) {
        id value = [wireGuard objectForKey:key];
        if (value != nil) [text appendFormat:@"%@ = %@\n", key, value];
    }
    [text appendFormat:@"[Peer]\nPublicKey = %@\n", [wireGuard objectForKey:@"publickey"] ?: @""];
    if ([wireGuard objectForKey:@"presharedkey"] != nil)
        [text appendFormat:@"PresharedKey = %@\n", [wireGuard objectForKey:@"presharedkey"]];
    NSString *host = self.host;
    if ([host rangeOfString:@":"].location != NSNotFound && ![host hasPrefix:@"["])
        host = [NSString stringWithFormat:@"[%@]", host];
    [text appendFormat:@"Endpoint = %@:%u\n", host, self.port];
    AWGConfig *config = [AWGConfig configFromWireguardString:text];
    if ([wireGuard objectForKey:@"address"] == nil) {
        config.ipv4Address = nil;
        config.ipv6Address = nil;
    }
    config.label = self.name;
    return config;
}

- (BOOL)isSupported {
    return [self unsupportedReason] == nil;
}

- (NSString *)unsupportedReason {
    if (self.protocol < 0 || self.protocol > 7) return @"Неизвестный протокол";
    if (self.protocol == 0 && !VLConfigEncryptionIsPlain(self.encryption) &&
        !VLEncryptionValidate([self.encryption UTF8String] ?: "")) return @"Некорректная настройка VLESS Encryption";
    if (self.protocol == 0 && self.headerType.length && ![self.headerType isEqualToString:@"none"]) return @"Не поддерживается маскировка заголовков TCP";
    if (self.protocol == 0 && self.flow.length && ![self.flow isEqualToString:@"xtls-rprx-vision"] && ![self.flow isEqualToString:@"xtls-rprx-vision-udp443"]) return @"Неизвестный flow VLESS";
    if (self.protocol == 0 && self.flow.length && self.security == VLSecurityNone) return @"Vision требует TLS или Reality";
    if (!self.sni.length || [self.sni lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > 253 ||
        [self.sni rangeOfCharacterFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].location != NSNotFound ||
        [self.sni rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) return @"Некорректное имя сервера TLS";
    if (self.alpn.count > 8) return @"Слишком много протоколов ALPN";
    NSUInteger alpnSize = 0;
    for (NSString *proto in self.alpn) {
        NSUInteger size = [proto lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
        if (!size || size > 255 || alpnSize + size + 1 > 256) return @"Некорректный список ALPN";
        alpnSize += size + 1;
    }
    if (self.security == VLSecurityUnknown) return @"Неизвестный режим защиты VLESS";
    if (self.transport == VLTransportUnknown) return @"Неизвестный транспорт VLESS";
    if (self.protocol == 0 && self.security == VLSecurityReality) {

        NSData *key = VLDecodeBase64(self.publicKey);
        uint8_t zero[32] = {0}, shortID[8];
        if (key.length != 32 || memcmp(key.bytes, zero, 32) == 0) return @"Некорректный pbk Reality (ожидается ключ X25519)";
        if (!VLDecodeHexBytes([self.shortID UTF8String], [self.shortID lengthOfBytesUsingEncoding:NSUTF8StringEncoding], shortID, sizeof(shortID))) return @"Некорректный sid Reality";
    }

    return nil;
}

- (NSString *)summary {
    NSString *sec = self.security == VLSecurityReality ? @"reality"
                  : self.security == VLSecurityTLS ? @"tls" : @"без шифра";
    NSString *tr = self.transport == VLTransportWS ? @"ws"
                 : self.transport == VLTransportXHTTP ? @"xhttp"
                 : self.transport == VLTransportGRPC ? @"grpc"
                 : self.transport == VLTransportHTTPUpgrade ? @"httpupgrade" : @"tcp";
    return [NSString stringWithFormat:@"%@:%u, %@/%@%@", self.host,
            self.port, sec, tr, self.flow.length ? [@", " stringByAppendingString:self.flow] : @""];
}

+ (NSString *)line:(NSString *)line named:(NSString *)name {
    if (![line isKindOfClass:[NSString class]] || line.length == 0) return nil;
    NSRange hash = [line rangeOfString:@"#"];
    if (hash.location != NSNotFound) line = [line substringToIndex:hash.location];
    if (![name isKindOfClass:[NSString class]] || name.length == 0) return line;
    return [line stringByAppendingFormat:@"#%@", VLEscape(name)];
}

- (void)dealloc
{
    [_name release]; [_host release]; [_uuid release]; [_sni release];
    [_flow release]; [_path release]; [_hostHeader release]; [_publicKey release];
    [_shortID release]; [_fingerprint release]; [_alpn release];
    [_encryption release]; [_headerType release]; [_pinnedCertificate release];
    [_packetEncoding release]; [_xrayVersion release]; [_serviceName release];
    [_authority release]; [_grpcUserAgent release]; [_mode release]; [_extra release];
    [_username release]; [_password release]; [_method release]; [_plugin release];
    [_wireGuard release]; [_obfsPassword release]; [_hopPorts release];
    [_earlyDataHeader release];
    [super dealloc];
}

@end
