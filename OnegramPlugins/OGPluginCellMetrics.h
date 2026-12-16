#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGPluginCellMetrics : NSObject

+ (NSDictionary *)snapshot;
+ (void)clear;

@end

FOUNDATION_EXPORT void OGPluginCellMetricsRecord(uint32_t index, double milliseconds);

#endif
