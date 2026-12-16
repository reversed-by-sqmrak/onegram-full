#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGSceneBudgetCache : NSCache
{
    NSHashTable *_tracked;
    unsigned int _sequence;
}

- (id)objectForKey:(id)key;
- (void)setObject:(id)object forKey:(id)key cost:(unsigned int)cost;
- (unsigned long long)memoryBytes;
- (void)trimToFraction:(double)fraction;

@end

#endif
