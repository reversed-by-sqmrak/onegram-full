#import "OGSceneBudgetCache.h"

#if OG_PLUGINS_AVAILABLE

#import "OGSceneCacheEntry.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGHacks.h"

@implementation OGSceneBudgetCache

- (id)init
{
    self = [super init];
    if (self != nil)
        self->_tracked = TGWeakObjectHashTable();
    return self;
}

- (id)objectForKey:(id)key
{
    OGSceneCacheEntry *entry = [super objectForKey:key];
    return [entry value];
}

- (void)setObject:(id)object forKey:(id)key cost:(unsigned int)cost
{
    if (object == nil || key == nil)
        return;
    OGSceneCacheEntry *entry = [[OGSceneCacheEntry alloc] init];
    [entry setKey:key];
    [entry setValue:object];
    [entry setCost:cost];
    @synchronized (self->_tracked)
    {
        self->_sequence += 1;
        [entry setSequence:self->_sequence];
        [self->_tracked addObject:entry];
    }
    [super setObject:entry forKey:key cost:cost];
}

- (unsigned long long)memoryBytes
{
    unsigned long long total = 0;
    @synchronized (self->_tracked)
    {
        for (OGSceneCacheEntry *entry in [self->_tracked allObjects])
            total += (unsigned long long)[entry cost];
    }
    return total;
}

- (void)trimToFraction:(double)fraction
{
    NSArray *entries;
    @synchronized (self->_tracked)
    {
        entries = [[self->_tracked allObjects] sortedArrayUsingComparator:^NSComparisonResult(id a, id b)
        {
            unsigned int left = [(OGSceneCacheEntry *)a sequence];
            unsigned int right = [(OGSceneCacheEntry *)b sequence];
            if (left < right)
                return NSOrderedAscending;
            if (left > right)
                return NSOrderedDescending;
            return NSOrderedSame;
        }];
    }
    unsigned long long total = 0;
    for (OGSceneCacheEntry *entry in entries)
        total += (unsigned long long)[entry cost];
    unsigned long long budget = (unsigned long long)((double)total * fraction);
    for (OGSceneCacheEntry *entry in entries)
    {
        if (total <= budget)
            break;
        id key = [entry key];
        OGSceneCacheEntry *current = [super objectForKey:key];
        if (current != entry)
            continue;
        [super removeObjectForKey:key];
        total -= (unsigned long long)[entry cost];
    }
}

@end

#endif
