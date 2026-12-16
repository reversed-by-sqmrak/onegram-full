#import "OGPluginCellMetrics.h"

#if OG_PLUGINS_AVAILABLE

#include <pthread.h>

typedef struct
{
    uint64_t samples;
    double totalMilliseconds;
    double peakMilliseconds;
} OGPluginCellMetricsEntry;

static pthread_mutex_t OGPluginCellMetricsLock = PTHREAD_MUTEX_INITIALIZER;
static OGPluginCellMetricsEntry OGPluginCellMetricsEntries[3];
static NSString *const OGPluginCellMetricsNames[3] = {@"dialog_layout", @"message_decoration", @"comment_cell"};

void OGPluginCellMetricsRecord(uint32_t index, double milliseconds)
{
    if (index >= 3)
        return;
    pthread_mutex_lock(&OGPluginCellMetricsLock);
    OGPluginCellMetricsEntries[index].samples++;
    OGPluginCellMetricsEntries[index].totalMilliseconds += milliseconds;
    if (milliseconds > OGPluginCellMetricsEntries[index].peakMilliseconds)
        OGPluginCellMetricsEntries[index].peakMilliseconds = milliseconds;
    pthread_mutex_unlock(&OGPluginCellMetricsLock);
}

@implementation OGPluginCellMetrics

+ (NSDictionary *)snapshot
{
    OGPluginCellMetricsEntry entries[3];
    pthread_mutex_lock(&OGPluginCellMetricsLock);
    memcpy(entries, OGPluginCellMetricsEntries, sizeof(entries));
    pthread_mutex_unlock(&OGPluginCellMetricsLock);
    NSMutableDictionary *result = [[NSMutableDictionary alloc] initWithCapacity:3];
    for (int index = 0; index != 3; index++)
    {
        if (entries[index].samples == 0)
            continue;
        result[OGPluginCellMetricsNames[index]] = @{
            @"samples": @(entries[index].samples),
            @"average_ms": @(entries[index].totalMilliseconds / (double)entries[index].samples),
            @"peak_ms": @(entries[index].peakMilliseconds)
        };
    }
    return result;
}

+ (void)clear
{
    pthread_mutex_lock(&OGPluginCellMetricsLock);
    memset(OGPluginCellMetricsEntries, 0, sizeof(OGPluginCellMetricsEntries));
    pthread_mutex_unlock(&OGPluginCellMetricsLock);
}

@end

#endif
