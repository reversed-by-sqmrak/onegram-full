#ifndef TG_LEGACY_TL_TLRPCSTATS_GETMEGAGROUPSTATS_H
#define TG_LEGACY_TL_TLRPCSTATS_GETMEGAGROUPSTATS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLstats_MegagroupStats;

@interface TLRPCstats_getMegagroupStats : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputChannel *channel;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCstats_getMegagroupStats$stats_getMegagroupStats : TLRPCstats_getMegagroupStats


@end

#endif
