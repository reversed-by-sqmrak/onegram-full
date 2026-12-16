#ifndef TG_LEGACY_TL_TLRPCMESSAGES_UPDATEPINNEDFORUMTOPIC_H
#define TG_LEGACY_TL_TLRPCMESSAGES_UPDATEPINNEDFORUMTOPIC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLUpdates;

@interface TLRPCmessages_updatePinnedForumTopic : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t topic_id;
@property (nonatomic) bool pinned;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_updatePinnedForumTopic$messages_updatePinnedForumTopic : TLRPCmessages_updatePinnedForumTopic


@end

#endif
