#import "OGWebSocketRelayDomains.h"

#if OG_PLUGINS_AVAILABLE

#include <stdlib.h>

#import "../OnegramCore/OGCoreHTTPSFetch.h"
#import "../OnegramCore/OGCoreSupport.h"

static NSString *const OGWebSocketRelayDomainsDefaultsKey = @"OGWebSocketRelayDomains";
static NSString *const OGWebSocketRelayDomainsFetchedAtKey = @"OGWebSocketRelayDomainsFetchedAt";
static NSString *const OGWebSocketRelayDomainsChangedNotification = @"OGWebSocketRelayDomainsDidChangeNotification";

static BOOL OGWebSocketRelayDomainIsValid(NSString *domain)
{
    NSUInteger length = domain.length;
    if (length == 0 || length > 253)
        return false;

    NSArray *labels = [domain componentsSeparatedByString:@"."];
    if (labels.count < 2)
        return false;

    for (NSString *label in labels)
    {
        NSUInteger labelLength = label.length;
        if (labelLength == 0 || labelLength > 63)
            return false;
        if ([label characterAtIndex:0] == '-' || [label characterAtIndex:labelLength - 1] == '-')
            return false;
        for (NSUInteger i = 0; i < labelLength; i++)
        {
            unichar character = [label characterAtIndex:i];
            if (!((character >= 'a' && character <= 'z') || (character >= 'A' && character <= 'Z') || (character >= '0' && character <= '9') || character == '-'))
                return false;
        }
    }

    NSString *lastLabel = [labels lastObject];
    if (lastLabel.length < 2)
        return false;
    for (NSUInteger i = 0; i < lastLabel.length; i++)
    {
        unichar character = [lastLabel characterAtIndex:i];
        if ((character >= 'a' && character <= 'z') || (character >= 'A' && character <= 'Z'))
            return true;
    }
    return false;
}

static int OGWebSocketRelayReceiveBody(void *context, const uint8_t *bytes, size_t length, int64_t expectedLength)
{
    [(__bridge NSMutableData *)context appendBytes:bytes length:length];
    return 0;
}

static NSString *OGWebSocketRelayRandomToken(void)
{
    static const char alphabet[] = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ";
    char token[8];
    for (int i = 0; i < 7; i++)
    {
        uint32_t value;
        do
        {
            value = arc4random();
        }
        while (value < 0x30);
        token[i] = alphabet[value % 52];
    }
    token[7] = 0;
    return [NSString stringWithUTF8String:token];
}

@implementation OGWebSocketRelayDomains
{
    dispatch_queue_t _queue;
    BOOL _refreshing;
    double _lastAttempt;
    NSArray *_domains;
}

+ (OGWebSocketRelayDomains *)shared
{
    static OGWebSocketRelayDomains *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        instance = [[OGWebSocketRelayDomains alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        _queue = dispatch_queue_create("org.onegram.websocket.relays", NULL);

        id stored = [[NSUserDefaults standardUserDefaults] objectForKey:OGWebSocketRelayDomainsDefaultsKey];
        if ([stored isKindOfClass:[NSArray class]])
        {
            NSMutableArray *valid = [NSMutableArray array];
            for (id value in (NSArray *)stored)
            {
                if ([value isKindOfClass:[NSString class]] && OGWebSocketRelayDomainIsValid(value))
                    [valid addObject:value];
            }
            if (valid.count >= 3)
                _domains = [valid copy];
        }
    }
    return self;
}

- (void)dealloc
{
    dispatch_release(_queue);
}

- (NSArray *)domains
{
    @synchronized(self)
    {
        return _domains;
    }
}

- (void)refreshIfStale
{
    double now = [NSDate timeIntervalSinceReferenceDate];
    @synchronized(self)
    {
        if (_refreshing)
            return;

        double fetchedAt = [[NSUserDefaults standardUserDefaults] doubleForKey:OGWebSocketRelayDomainsFetchedAtKey];
        if (now - fetchedAt < 3600.0 && fetchedAt <= now)
            return;
        if (now - _lastAttempt < 300.0)
            return;

        _refreshing = true;
        _lastAttempt = now;
    }

    dispatch_async(_queue, ^
    {
        @autoreleasepool
        {
            [self refreshOnQueue];
        }
        @synchronized(self)
        {
            _refreshing = false;
        }
    });
}

- (void)refreshOnQueue
{
    NSString *token = OGWebSocketRelayRandomToken();
    NSString *path = [NSString stringWithFormat:@"%@?%@", @"/Flowseal/tg-ws-proxy/main/.github/cfproxy-domains.txt", token];

    NSMutableData *body = [NSMutableData data];
    const char *headers[] = {"User-Agent: Onegram", "Accept: text/plain", NULL};
    OGCoreFetchRequest request;
    memset(&request, 0, sizeof(request));
    request.host = "raw.githubusercontent.com";
    request.port = 443;
    request.path = [path UTF8String];
    request.headers = headers;
    request.idleTimeoutSeconds = 15;
    request.maximumBodyLength = 0x10000;
    request.receiveBody = OGWebSocketRelayReceiveBody;
    request.context = (__bridge void *)body;

    OGCoreFetchHead head;
    memset(&head, 0, sizeof(head));
    OGCoreFetchStatus status = OGCoreHTTPSFetch(&request, &head);
    if (status != OGCoreFetchStatusOK || head.statusCode != 200)
    {
        OGCoreLog(@"[websocket] relay list refresh failed: status %d, HTTP %d", (int)status, head.statusCode);
        return;
    }

    NSString *text = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding];
    if (text == nil)
    {
        OGCoreLog(@"[websocket] relay list refresh returned too few valid domains, keeping the current list");
        return;
    }

    NSMutableArray *domains = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    NSCharacterSet *trimSet = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSCharacterSet *newlineSet = [NSCharacterSet newlineCharacterSet];

    for (NSString *rawLine in [text componentsSeparatedByCharactersInSet:newlineSet])
    {
        NSString *line = [rawLine stringByTrimmingCharactersInSet:trimSet];
        if (line.length == 0 || [line hasPrefix:@"#"])
            continue;

        NSString *candidate = line;
        if ([candidate hasSuffix:@".com"])
        {
            NSString *prefix = [candidate substringToIndex:candidate.length - 4];
            NSInteger letterCount = 0;
            for (NSUInteger i = 0; i < prefix.length; i++)
            {
                unichar character = [prefix characterAtIndex:i];
                if ((character >= 'a' && character <= 'z') || (character >= 'A' && character <= 'Z'))
                    letterCount++;
            }

            NSMutableString *shifted = [NSMutableString stringWithString:prefix];
            for (NSUInteger i = 0; i < prefix.length; i++)
            {
                unichar character = [prefix characterAtIndex:i];
                if (!((character >= 'a' && character <= 'z') || (character >= 'A' && character <= 'Z')))
                    continue;
                unichar base = character >= 'a' ? 'a' : 'A';
                NSInteger offset = ((NSInteger)character - letterCount - base) % 26;
                if (offset < 0)
                    offset += 26;
                unichar shiftedCharacter = (unichar)(base + offset);
                [shifted replaceCharactersInRange:NSMakeRange(i, 1) withString:[NSString stringWithCharacters:&shiftedCharacter length:1]];
            }
            candidate = [shifted stringByAppendingString:@".co.uk"];
        }

        candidate = [candidate lowercaseString];
        if (OGWebSocketRelayDomainIsValid(candidate) && ![seen containsObject:candidate])
        {
            [seen addObject:candidate];
            [domains addObject:candidate];
        }
    }

    if (domains.count <= 2)
    {
        OGCoreLog(@"[websocket] relay list refresh returned too few valid domains, keeping the current list");
        return;
    }

    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setDouble:[NSDate timeIntervalSinceReferenceDate] forKey:OGWebSocketRelayDomainsFetchedAtKey];
    BOOL changed = false;
    @synchronized(self)
    {
        changed = ![_domains isEqualToArray:domains];
        if (changed)
            _domains = [domains copy];
    }
    if (changed)
        [defaults setObject:domains forKey:OGWebSocketRelayDomainsDefaultsKey];
    [defaults synchronize];

    OGCoreLog(@"[websocket] relay list refreshed: %lu domains%@", (unsigned long)domains.count, changed ? @", changed" : @"");
    if (changed)
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [[NSNotificationCenter defaultCenter] postNotificationName:OGWebSocketRelayDomainsChangedNotification object:self];
        });
    }
}

@end

#endif
