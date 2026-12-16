#ifndef TG_LEGACY_TL_TLPREMIUM_BOOSTSLIST_H
#define TG_LEGACY_TL_TLPREMIUM_BOOSTSLIST_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLpremium_BoostsList : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) int32_t count;
@property (nonatomic, retain) NSArray *boosts;
@property (nonatomic, retain) NSString *next_offset;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLpremium_BoostsList$premium_boostsList : TLpremium_BoostsList


@end

#endif
