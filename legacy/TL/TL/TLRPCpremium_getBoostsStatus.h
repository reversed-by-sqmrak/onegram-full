#ifndef TG_LEGACY_TL_TLRPCPREMIUM_GETBOOSTSSTATUS_H
#define TG_LEGACY_TL_TLRPCPREMIUM_GETBOOSTSSTATUS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLpremium_BoostsStatus;

@interface TLRPCpremium_getBoostsStatus : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCpremium_getBoostsStatus$premium_getBoostsStatus : TLRPCpremium_getBoostsStatus


@end

#endif
