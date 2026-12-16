#ifndef TG_LEGACY_TL_TLPREMIUM_BOOSTSSTATUS_H
#define TG_LEGACY_TL_TLPREMIUM_BOOSTSSTATUS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLStatsPercentValue;

@interface TLpremium_BoostsStatus : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) int32_t level;
@property (nonatomic) int32_t current_level_boosts;
@property (nonatomic) int32_t boosts;
@property (nonatomic) int32_t gift_boosts;
@property (nonatomic) int32_t next_level_boosts;
@property (nonatomic, retain) TLStatsPercentValue *premium_audience;
@property (nonatomic, retain) NSString *boost_url;
@property (nonatomic, retain) NSArray *prepaid_giveaways;
@property (nonatomic, retain) NSArray *my_boost_slots;

@end

@interface TLpremium_BoostsStatus$premium_boostsStatus : TLpremium_BoostsStatus


@end

#endif
