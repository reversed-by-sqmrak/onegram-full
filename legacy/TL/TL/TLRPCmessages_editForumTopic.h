#ifndef TG_LEGACY_TL_TLRPCMESSAGES_EDITFORUMTOPIC_H
#define TG_LEGACY_TL_TLRPCMESSAGES_EDITFORUMTOPIC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLUpdates;

@interface TLRPCmessages_editForumTopic : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t topic_id;
@property (nonatomic, retain) NSString *title;
@property (nonatomic) int64_t icon_emoji_id;
@property (nonatomic) bool closed;
@property (nonatomic) bool hidden;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_editForumTopic$messages_editForumTopic : TLRPCmessages_editForumTopic


@end

#endif
