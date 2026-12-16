#ifndef TG_LEGACY_TL_TLRPCSTATS_LOADASYNCGRAPH_H
#define TG_LEGACY_TL_TLRPCSTATS_LOADASYNCGRAPH_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLStatsGraph;

@interface TLRPCstats_loadAsyncGraph : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) NSString *token;
@property (nonatomic) int64_t x;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCstats_loadAsyncGraph$stats_loadAsyncGraph : TLRPCstats_loadAsyncGraph


@end

#endif
