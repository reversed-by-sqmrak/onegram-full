#ifndef TG_LEGACY_TL_TLRPCMESSAGES_REORDERPINNEDFORUMTOPICS_H
#define TG_LEGACY_TL_TLRPCMESSAGES_REORDERPINNEDFORUMTOPICS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLUpdates;

@interface TLRPCmessages_reorderPinnedForumTopics : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSArray *order;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_reorderPinnedForumTopics$messages_reorderPinnedForumTopics : TLRPCmessages_reorderPinnedForumTopics


@end

#endif
