#ifndef TG_LEGACY_TL_TLRPCCHANNELS_RESTRICTSPONSOREDMESSAGES_H
#define TG_LEGACY_TL_TLRPCCHANNELS_RESTRICTSPONSOREDMESSAGES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_restrictSponsoredMessages : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) bool restricted;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_restrictSponsoredMessages$channels_restrictSponsoredMessages : TLRPCchannels_restrictSponsoredMessages


@end

#endif
