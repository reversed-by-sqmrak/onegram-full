#import "OGMASQUEIdentity.h"

#if OG_PLUGINS_AVAILABLE

#import <arpa/inet.h>

#import "../OnegramCore/AWGCrypto.h"
#import "../OnegramCore/OGCoreJSON.h"

static uint8_t *OGMASQUEDecodePublicKey(const char *text, int *length)
{
    if (text == NULL || length == NULL)
        return NULL;
    NSString *encoded = [NSString stringWithUTF8String:text];
    NSData *data = encoded != nil ? [AWGCrypto base64Decode:encoded] : nil;
    if (data.length == 0)
        return NULL;
    uint8_t *bytes = malloc(data.length);
    if (bytes == NULL)
        return NULL;
    memcpy(bytes, data.bytes, data.length);
    *length = (int)data.length;
    return bytes;
}

static NSString *OGMASQUEEndpoint(NSString *value)
{
    if (![value isKindOfClass:[NSString class]] || value.length == 0)
        return nil;

    if ([value hasPrefix:@"["])
    {
        NSRange closing = [value rangeOfString:@"]"];
        if (closing.location >= 2 && closing.location != NSNotFound)
            return [value substringWithRange:NSMakeRange(1, closing.location - 1)];
        return nil;
    }

    NSRange lastColon = [value rangeOfString:@":" options:NSBackwardsSearch];
    if (lastColon.location == NSNotFound)
        return value;
    NSRange firstColon = [value rangeOfString:@":"];
    if (firstColon.location == lastColon.location)
        return [value substringToIndex:lastColon.location];
    return value;
}

@implementation OGMASQUEIdentity

+ (instancetype)identityWithEnrollmentData:(NSData *)data deviceID:(NSString *)deviceID accessToken:(NSString *)accessToken privateKey:(NSData *)privateKey error:(NSError **)error
{
    NSError *jsonError = nil;
    id root = OGCoreJSONObjectWithData(data, &jsonError);
    id config = [root isKindOfClass:[NSDictionary class]] ? [root objectForKey:@"config"] : nil;
    if (![config isKindOfClass:[NSDictionary class]])
    {
        if (error != NULL)
        {
            if (jsonError != nil)
            {
                *error = jsonError;
            }
            else
            {
                NSDictionary *userInfo = [NSDictionary dictionaryWithObject:@"MASQUE enrollment response carries no config" forKey:NSLocalizedDescriptionKey];
                *error = [NSError errorWithDomain:@"OGMASQUEIdentity" code:1 userInfo:userInfo];
            }
        }
        return nil;
    }

    id peers = [config objectForKey:@"peers"];
    id peer = nil;
    if ([peers isKindOfClass:[NSArray class]] && [(NSArray *)peers count] != 0)
        peer = [(NSArray *)peers objectAtIndex:0];
    if (![peer isKindOfClass:[NSDictionary class]])
    {
        if (error != NULL)
        {
            NSDictionary *userInfo = [NSDictionary dictionaryWithObject:@"MASQUE enrollment response carries no peer" forKey:NSLocalizedDescriptionKey];
            *error = [NSError errorWithDomain:@"OGMASQUEIdentity" code:2 userInfo:userInfo];
        }
        return nil;
    }

    id publicKeyValue = [peer objectForKey:@"public_key"];
    int keyLength = 0;
    uint8_t *keyBytes = nil;
    if ([publicKeyValue isKindOfClass:[NSString class]])
        keyBytes = OGMASQUEDecodePublicKey([publicKeyValue UTF8String], &keyLength);
    if (keyBytes == NULL)
    {
        if (error != NULL)
        {
            NSDictionary *userInfo = [NSDictionary dictionaryWithObject:@"MASQUE enrollment response carries no endpoint key" forKey:NSLocalizedDescriptionKey];
            *error = [NSError errorWithDomain:@"OGMASQUEIdentity" code:3 userInfo:userInfo];
        }
        return nil;
    }

    id endpoint = [peer objectForKey:@"endpoint"];
    id interface = [config objectForKey:@"interface"];
    id addresses = [interface isKindOfClass:[NSDictionary class]] ? [interface objectForKey:@"addresses"] : nil;

    OGMASQUEIdentity *identity = [[OGMASQUEIdentity alloc] init];
    identity.deviceID = deviceID;
    identity.accessToken = accessToken;
    identity.privateKey = privateKey;
    identity.peerPublicKey = [NSData dataWithBytes:keyBytes length:(NSUInteger)keyLength];
    free(keyBytes);

    if ([endpoint isKindOfClass:[NSDictionary class]])
    {
        identity.endpointV4 = OGMASQUEEndpoint([endpoint objectForKey:@"v4"]);
        identity.endpointV6 = OGMASQUEEndpoint([endpoint objectForKey:@"v6"]);
    }
    identity.endpointHTTP2V4 = @"162.159.198.2";

    if ([addresses isKindOfClass:[NSDictionary class]])
    {
        id ipv4 = [addresses objectForKey:@"v4"];
        id ipv6 = [addresses objectForKey:@"v6"];
        if ([ipv4 isKindOfClass:[NSString class]])
            identity.ipv4Address = ipv4;
        if ([ipv6 isKindOfClass:[NSString class]])
            identity.ipv6Address = ipv6;
    }

    if (![identity isUsable])
    {
        if (error != NULL)
        {
            NSDictionary *userInfo = [NSDictionary dictionaryWithObject:@"MASQUE enrollment response is incomplete" forKey:NSLocalizedDescriptionKey];
            *error = [NSError errorWithDomain:@"OGMASQUEIdentity" code:4 userInfo:userInfo];
        }
        return nil;
    }
    return identity;
}

- (BOOL)isUsable
{
    if (self.deviceID.length == 0 || self.accessToken.length == 0 || self.privateKey.length == 0 || self.peerPublicKey.length == 0)
        return false;
    if (self.endpointV4.length == 0 || self.endpointHTTP2V4.length == 0 || self.ipv4Address.length == 0)
        return false;

    struct in_addr address;
    if (inet_pton(AF_INET, [self.endpointV4 UTF8String], &address) != 1)
        return false;
    if (inet_pton(AF_INET, [self.endpointHTTP2V4 UTF8String], &address) != 1)
        return false;
    if (inet_pton(AF_INET, [self.ipv4Address UTF8String], &address) != 1)
        return false;
    return true;
}

- (instancetype)initWithCoder:(NSCoder *)coder
{
    self = [super init];
    if (self != nil)
    {
        _deviceID = [[coder decodeObjectForKey:@"deviceID"] copy];
        _accessToken = [[coder decodeObjectForKey:@"accessToken"] copy];
        _privateKey = [[coder decodeObjectForKey:@"privateKey"] copy];
        _peerPublicKey = [[coder decodeObjectForKey:@"peerPublicKey"] copy];
        _endpointV4 = [[coder decodeObjectForKey:@"endpointV4"] copy];
        _endpointV6 = [[coder decodeObjectForKey:@"endpointV6"] copy];
        _endpointHTTP2V4 = [[coder decodeObjectForKey:@"endpointHTTP2V4"] copy];
        _ipv4Address = [[coder decodeObjectForKey:@"ipv4Address"] copy];
        _ipv6Address = [[coder decodeObjectForKey:@"ipv6Address"] copy];
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeObject:self.deviceID forKey:@"deviceID"];
    [coder encodeObject:self.accessToken forKey:@"accessToken"];
    [coder encodeObject:self.privateKey forKey:@"privateKey"];
    [coder encodeObject:self.peerPublicKey forKey:@"peerPublicKey"];
    [coder encodeObject:self.endpointV4 forKey:@"endpointV4"];
    [coder encodeObject:self.endpointV6 forKey:@"endpointV6"];
    [coder encodeObject:self.endpointHTTP2V4 forKey:@"endpointHTTP2V4"];
    [coder encodeObject:self.ipv4Address forKey:@"ipv4Address"];
    [coder encodeObject:self.ipv6Address forKey:@"ipv6Address"];
}

- (void)dealloc
{
}

@end

#endif
