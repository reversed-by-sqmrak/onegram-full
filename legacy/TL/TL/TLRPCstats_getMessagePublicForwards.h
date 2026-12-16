#ifndef TG_LEGACY_TL_TLRPCSTATS_GETMESSAGEPUBLICFORWARDS_H
#define TG_LEGACY_TL_TLRPCSTATS_GETMESSAGEPUBLICFORWARDS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLstats_PublicForwards;

@interface TLRPCstats_getMessagePublicForwards : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) int32_t msg_id;
@property (nonatomic, retain) NSString *offset;
@property (nonatomic) int32_t limit;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCstats_getMessagePublicForwards$stats_getMessagePublicForwards : TLRPCstats_getMessagePublicForwards


@end

#endif
