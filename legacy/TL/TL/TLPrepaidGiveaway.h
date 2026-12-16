#ifndef TG_LEGACY_TL_TLPREPAIDGIVEAWAY_H
#define TG_LEGACY_TL_TLPREPAIDGIVEAWAY_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLPrepaidGiveaway : NSObject <TLObject>


@end

@interface TLPrepaidGiveaway$prepaidGiveaway : TLPrepaidGiveaway

@property (nonatomic) int64_t n_id;
@property (nonatomic) int32_t months;
@property (nonatomic) int32_t quantity;
@property (nonatomic) int32_t date;

@end

@interface TLPrepaidGiveaway$prepaidStarsGiveaway : TLPrepaidGiveaway

@property (nonatomic) int64_t n_id;
@property (nonatomic) int64_t stars;
@property (nonatomic) int32_t quantity;
@property (nonatomic) int32_t boosts;
@property (nonatomic) int32_t date;

@end

#endif
