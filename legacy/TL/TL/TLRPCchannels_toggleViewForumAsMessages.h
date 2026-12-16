#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEVIEWFORUMASMESSAGES_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEVIEWFORUMASMESSAGES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_toggleViewForumAsMessages : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) bool enabled;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleViewForumAsMessages$channels_toggleViewForumAsMessages : TLRPCchannels_toggleViewForumAsMessages


@end

#endif
