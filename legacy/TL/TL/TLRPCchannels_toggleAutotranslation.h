#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEAUTOTRANSLATION_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEAUTOTRANSLATION_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_toggleAutotranslation : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) bool enabled;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleAutotranslation$channels_toggleAutotranslation : TLRPCchannels_toggleAutotranslation


@end

#endif
