#ifndef TG_LEGACY_TL_TLSTATSGROUPTOPPOSTER_H
#define TG_LEGACY_TL_TLSTATSGROUPTOPPOSTER_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLStatsGroupTopPoster : NSObject <TLObject>

@property (nonatomic) int64_t user_id;
@property (nonatomic) int32_t messages;
@property (nonatomic) int32_t avg_chars;

@end

@interface TLStatsGroupTopPoster$statsGroupTopPoster : TLStatsGroupTopPoster


@end

#endif
