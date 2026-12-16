#ifndef TG_LEGACY_TL_TLSTATSDATERANGEDAYS_H
#define TG_LEGACY_TL_TLSTATSDATERANGEDAYS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLStatsDateRangeDays : NSObject <TLObject>

@property (nonatomic) int32_t min_date;
@property (nonatomic) int32_t max_date;

@end

@interface TLStatsDateRangeDays$statsDateRangeDays : TLStatsDateRangeDays


@end

#endif
