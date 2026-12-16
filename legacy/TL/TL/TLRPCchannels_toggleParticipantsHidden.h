#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEPARTICIPANTSHIDDEN_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEPARTICIPANTSHIDDEN_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_toggleParticipantsHidden : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) bool enabled;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleParticipantsHidden$channels_toggleParticipantsHidden : TLRPCchannels_toggleParticipantsHidden


@end

#endif
