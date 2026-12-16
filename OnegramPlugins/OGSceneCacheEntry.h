#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGSceneCacheEntry : NSObject
{
    unsigned int _sequence;
    id _key;
    unsigned int _cost;
    id _value;
}

@property (nonatomic, strong) id value;
@property (nonatomic, strong) id key;
@property (nonatomic) unsigned int cost;
@property (nonatomic) unsigned int sequence;

@end

#endif
