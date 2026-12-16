#ifndef TG_LEGACY_TL_TLSTATSPERCENTVALUE_H
#define TG_LEGACY_TL_TLSTATSPERCENTVALUE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLStatsPercentValue : NSObject <TLObject>

@property (nonatomic) double part;
@property (nonatomic) double total;

@end

@interface TLStatsPercentValue$statsPercentValue : TLStatsPercentValue


@end

#endif
