#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEUSERNAME_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEUSERNAME_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;

@interface TLRPCchannels_toggleUsername : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic, retain) NSString *username;
@property (nonatomic) bool active;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleUsername$channels_toggleUsername : TLRPCchannels_toggleUsername


@end

#endif
