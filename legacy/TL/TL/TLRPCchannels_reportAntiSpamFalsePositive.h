#ifndef TG_LEGACY_TL_TLRPCCHANNELS_REPORTANTISPAMFALSEPOSITIVE_H
#define TG_LEGACY_TL_TLRPCCHANNELS_REPORTANTISPAMFALSEPOSITIVE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;

@interface TLRPCchannels_reportAntiSpamFalsePositive : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) int32_t msg_id;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_reportAntiSpamFalsePositive$channels_reportAntiSpamFalsePositive : TLRPCchannels_reportAntiSpamFalsePositive


@end

#endif
