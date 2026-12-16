#ifndef TG_LEGACY_TL_TLRPCPREMIUM_GETBOOSTSLIST_H
#define TG_LEGACY_TL_TLRPCPREMIUM_GETBOOSTSLIST_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLpremium_BoostsList;

@interface TLRPCpremium_getBoostsList : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSString *offset;
@property (nonatomic) int32_t limit;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCpremium_getBoostsList$premium_getBoostsList : TLRPCpremium_getBoostsList


@end

#endif
