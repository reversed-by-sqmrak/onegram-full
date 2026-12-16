#import "OGPluginSDKService.h"

#if OG_PLUGINS_AVAILABLE

#include <pthread.h>

#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

static NSArray *OGSDKServiceConfiguration = nil;
static NSMutableDictionary *OGSDKServiceEntries = nil;
static uint32_t OGSDKServiceSequence = 0;
static pthread_mutex_t OGSDKServiceLock = PTHREAD_MUTEX_INITIALIZER;

static bool OGSDKServiceRuleMatches(NSDictionary *rule, NSString *text)
{
    if (![rule isKindOfClass:[NSDictionary class]] || text.length == 0)
        return false;
    id prefix = rule[@"prefix"];
    if (![prefix isKindOfClass:[NSString class]] || ![text hasPrefix:prefix])
        return false;
    id suffix = rule[@"suffix"];
    if ([suffix isKindOfClass:[NSString class]] && [suffix length] != 0 && ![text hasSuffix:suffix])
        return false;
    return true;
}

bool OGPluginUIServiceMessageCandidate(NSString *text)
{
    if (!OGPluginUIWants(OGPluginUIInterestServiceMessages) || text.length == 0)
        return false;
    bool matched = false;
    pthread_mutex_lock(&OGSDKServiceLock);
    for (NSDictionary *rule in OGSDKServiceConfiguration)
    {
        if (OGSDKServiceRuleMatches(rule, text))
        {
            matched = true;
            break;
        }
    }
    pthread_mutex_unlock(&OGSDKServiceLock);
    return matched;
}

NSDictionary *OGPluginUIServiceMessageDescription(int64_t peerId, int32_t messageId, NSString *text, bool outgoing, bool hasDocument)
{
    if (!OGPluginUIWants(OGPluginUIInterestServiceMessages) || text.length == 0 || messageId == 0)
        return nil;
    pthread_mutex_lock(&OGSDKServiceLock);
    NSDictionary *rule = nil;
    for (NSDictionary *candidate in OGSDKServiceConfiguration)
    {
        if (OGSDKServiceRuleMatches(candidate, text))
        {
            rule = candidate;
            break;
        }
    }
    if (rule == nil)
    {
        pthread_mutex_unlock(&OGSDKServiceLock);
        return nil;
    }
    NSString *key = [NSString stringWithFormat:@"%lld:%d:%d:%d:%@",
                     (long long)peerId,
                     (int)messageId,
                     outgoing ? 1 : 0,
                     hasDocument ? 1 : 0,
                     text];
    NSMutableDictionary *entry = OGSDKServiceEntries[key];
    if (entry != nil)
    {
        id description = entry[@"description"];
        pthread_mutex_unlock(&OGSDKServiceLock);
        return [description isKindOfClass:[NSDictionary class]] ? description : nil;
    }
    if (OGSDKServiceEntries == nil)
        OGSDKServiceEntries = [[NSMutableDictionary alloc] init];
    if (OGSDKServiceEntries.count >= 0x800)
        [OGSDKServiceEntries removeAllObjects];
    NSString *version = [rule[@"version"] isKindOfClass:[NSString class]] ? rule[@"version"] : @"";
    NSMutableDictionary *created = [@{
        @"peerId": @(peerId),
        @"messageId": @(messageId),
        @"version": version,
        @"description": @"pending"
    } mutableCopy];
    OGSDKServiceEntries[key] = created;
    uint32_t sequence = OGSDKServiceSequence;
    pthread_mutex_unlock(&OGSDKServiceLock);
    NSDictionary *message = @{
        @"peer_id": @(peerId),
        @"message_id": @(messageId),
        @"text": text,
        @"outgoing": @(outgoing),
        @"has_document": @(hasDocument)
    };
    NSDictionary *event = @{@"event": @"resolve", @"message": message};
    void (^completion)(id) = ^(id result)
    {
        pthread_mutex_lock(&OGSDKServiceLock);
        bool current = sequence == OGSDKServiceSequence && OGSDKServiceEntries[key] == created;
        if (current)
        {
            if ([result isKindOfClass:[NSDictionary class]])
                created[@"description"] = result;
            else
                created[@"description"] = [NSNull null];
        }
        pthread_mutex_unlock(&OGSDKServiceLock);
        if (current && result != nil)
            OGPluginUIServiceMessageChanged(peerId, messageId);
    };
    OGPluginUIEmitEvent(@"service_message", event, nil, completion);
    return nil;
}

void OGPluginUIServiceMessageAction(int64_t peerId, int32_t messageId, NSString *text, bool outgoing, bool hasDocument, NSString *identifier)
{
    if (!OGPluginUIWants(OGPluginUIInterestServiceMessages) || identifier.length == 0)
        return;
    NSDictionary *message = @{
        @"peer_id": @(peerId),
        @"message_id": @(messageId),
        @"text": text != nil ? text : @"",
        @"outgoing": @(outgoing),
        @"has_document": @(hasDocument)
    };
    NSDictionary *event = @{
        @"event": @"action",
        @"message": message,
        @"identifier": identifier
    };
    OGPluginUIEmitEvent(@"service_message", event, nil, nil);
}

@implementation OGPluginSDKService

+ (void)invalidate
{
    if (![NSThread isMainThread])
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [self invalidate];
        });
        return;
    }
    pthread_mutex_lock(&OGSDKServiceLock);
    [OGSDKServiceEntries removeAllObjects];
    OGSDKServiceSequence++;
    pthread_mutex_unlock(&OGSDKServiceLock);
    OGPluginUIServiceMessageChanged(0, 0);
}

+ (void)configure:(id)configuration
{
    if (![NSThread isMainThread])
    {
        NSArray *array = [configuration isKindOfClass:[NSArray class]] ? [configuration copy] : @[];
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [self configure:array];
        });
        return;
    }
    NSArray *array = [configuration isKindOfClass:[NSArray class]] ? configuration : @[];
    pthread_mutex_lock(&OGSDKServiceLock);
    if ([OGSDKServiceConfiguration isEqualToArray:array])
    {
        pthread_mutex_unlock(&OGSDKServiceLock);
        return;
    }
    OGSDKServiceConfiguration = [array copy];
    [OGSDKServiceEntries removeAllObjects];
    OGSDKServiceSequence++;
    pthread_mutex_unlock(&OGSDKServiceLock);
    OGPluginUIServiceMessageChanged(0, 0);
}

+ (void)updatePeer:(int64_t)peerId message:(int)messageId description:(id)description version:(id)version
{
    if (![NSThread isMainThread])
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [self updatePeer:peerId message:messageId description:description version:version];
        });
        return;
    }
    pthread_mutex_lock(&OGSDKServiceLock);
    for (NSString *key in OGSDKServiceEntries)
    {
        NSMutableDictionary *entry = OGSDKServiceEntries[key];
        if ([entry[@"peerId"] longLongValue] != peerId)
            continue;
        if ([entry[@"messageId"] intValue] != messageId)
            continue;
        id entryVersion = entry[@"version"];
        if (![entryVersion isKindOfClass:[NSString class]] || ![(NSString *)entryVersion isEqualToString:version])
            continue;
        if ([description isKindOfClass:[NSDictionary class]])
            entry[@"description"] = description;
        else
            entry[@"description"] = [NSNull null];
    }
    pthread_mutex_unlock(&OGSDKServiceLock);
    OGPluginUIServiceMessageChanged(peerId, messageId);
}

@end

#endif
