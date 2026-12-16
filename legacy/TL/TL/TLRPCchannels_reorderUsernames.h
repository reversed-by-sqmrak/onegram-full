#ifndef TG_LEGACY_TL_TLRPCCHANNELS_REORDERUSERNAMES_H
#define TG_LEGACY_TL_TLRPCCHANNELS_REORDERUSERNAMES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;

@interface TLRPCchannels_reorderUsernames : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic, retain) NSArray *order;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_reorderUsernames$channels_reorderUsernames : TLRPCchannels_reorderUsernames


@end

#endif
