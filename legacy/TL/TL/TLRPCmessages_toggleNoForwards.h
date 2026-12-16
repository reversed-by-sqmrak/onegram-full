#ifndef TG_LEGACY_TL_TLRPCMESSAGES_TOGGLENOFORWARDS_H
#define TG_LEGACY_TL_TLRPCMESSAGES_TOGGLENOFORWARDS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLUpdates;

@interface TLRPCmessages_toggleNoForwards : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) bool enabled;
@property (nonatomic) int32_t request_msg_id;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_toggleNoForwards$messages_toggleNoForwards : TLRPCmessages_toggleNoForwards


@end

#endif
