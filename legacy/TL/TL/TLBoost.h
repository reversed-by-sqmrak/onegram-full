#ifndef TG_LEGACY_TL_TLBOOST_H
#define TG_LEGACY_TL_TLBOOST_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLBoost : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) NSString *n_id;
@property (nonatomic) int64_t user_id;
@property (nonatomic) int32_t giveaway_msg_id;
@property (nonatomic) int32_t date;
@property (nonatomic) int32_t expires;
@property (nonatomic, retain) NSString *used_gift_slug;
@property (nonatomic) int32_t multiplier;
@property (nonatomic) int64_t stars;

@end

@interface TLBoost$boost : TLBoost


@end

#endif
