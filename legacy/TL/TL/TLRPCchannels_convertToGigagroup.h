#ifndef TG_LEGACY_TL_TLRPCCHANNELS_CONVERTTOGIGAGROUP_H
#define TG_LEGACY_TL_TLRPCCHANNELS_CONVERTTOGIGAGROUP_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_convertToGigagroup : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_convertToGigagroup$channels_convertToGigagroup : TLRPCchannels_convertToGigagroup


@end

#endif
