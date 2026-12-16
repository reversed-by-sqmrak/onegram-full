#ifndef TG_LEGACY_TL_TLRPCSTATS_GETBROADCASTSTATS_H
#define TG_LEGACY_TL_TLRPCSTATS_GETBROADCASTSTATS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLstats_BroadcastStats;

@interface TLRPCstats_getBroadcastStats : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputChannel *channel;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCstats_getBroadcastStats$stats_getBroadcastStats : TLRPCstats_getBroadcastStats


@end

#endif
