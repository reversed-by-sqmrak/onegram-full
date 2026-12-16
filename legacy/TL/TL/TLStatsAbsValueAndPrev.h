#ifndef TG_LEGACY_TL_TLSTATSABSVALUEANDPREV_H
#define TG_LEGACY_TL_TLSTATSABSVALUEANDPREV_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLStatsAbsValueAndPrev : NSObject <TLObject>

@property (nonatomic) double current;
@property (nonatomic) double previous;

@end

@interface TLStatsAbsValueAndPrev$statsAbsValueAndPrev : TLStatsAbsValueAndPrev


@end

#endif
