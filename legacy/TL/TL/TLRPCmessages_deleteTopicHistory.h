#ifndef TG_LEGACY_TL_TLRPCMESSAGES_DELETETOPICHISTORY_H
#define TG_LEGACY_TL_TLRPCMESSAGES_DELETETOPICHISTORY_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLmessages_AffectedHistory;

@interface TLRPCmessages_deleteTopicHistory : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t top_msg_id;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_deleteTopicHistory$messages_deleteTopicHistory : TLRPCmessages_deleteTopicHistory


@end

#endif
