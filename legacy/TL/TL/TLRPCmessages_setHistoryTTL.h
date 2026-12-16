#ifndef TG_LEGACY_TL_TLRPCMESSAGES_SETHISTORYTTL_H
#define TG_LEGACY_TL_TLRPCMESSAGES_SETHISTORYTTL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLUpdates;

@interface TLRPCmessages_setHistoryTTL : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t period;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_setHistoryTTL$messages_setHistoryTTL : TLRPCmessages_setHistoryTTL


@end

#endif
