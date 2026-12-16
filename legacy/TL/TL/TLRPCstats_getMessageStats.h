#ifndef TG_LEGACY_TL_TLRPCSTATS_GETMESSAGESTATS_H
#define TG_LEGACY_TL_TLRPCSTATS_GETMESSAGESTATS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLstats_MessageStats;

@interface TLRPCstats_getMessageStats : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) int32_t msg_id;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCstats_getMessageStats$stats_getMessageStats : TLRPCstats_getMessageStats


@end

#endif
