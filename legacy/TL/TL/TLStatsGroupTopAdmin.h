#ifndef TG_LEGACY_TL_TLSTATSGROUPTOPADMIN_H
#define TG_LEGACY_TL_TLSTATSGROUPTOPADMIN_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLStatsGroupTopAdmin : NSObject <TLObject>

@property (nonatomic) int64_t user_id;
@property (nonatomic) int32_t deleted;
@property (nonatomic) int32_t kicked;
@property (nonatomic) int32_t banned;

@end

@interface TLStatsGroupTopAdmin$statsGroupTopAdmin : TLStatsGroupTopAdmin


@end

#endif
