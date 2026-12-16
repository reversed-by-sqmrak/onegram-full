#ifndef TG_LEGACY_TL_TLSTARSSUBSCRIPTIONPRICING_H
#define TG_LEGACY_TL_TLSTARSSUBSCRIPTIONPRICING_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLStarsSubscriptionPricing : NSObject <TLObject>

@property (nonatomic) int32_t period;
@property (nonatomic) int64_t amount;

@end

@interface TLStarsSubscriptionPricing$starsSubscriptionPricing : TLStarsSubscriptionPricing


@end

#endif
