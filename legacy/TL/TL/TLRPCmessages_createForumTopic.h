#ifndef TG_LEGACY_TL_TLRPCMESSAGES_CREATEFORUMTOPIC_H
#define TG_LEGACY_TL_TLRPCMESSAGES_CREATEFORUMTOPIC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLUpdates;

@interface TLRPCmessages_createForumTopic : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSString *title;
@property (nonatomic) int32_t icon_color;
@property (nonatomic) int64_t icon_emoji_id;
@property (nonatomic) int64_t random_id;
@property (nonatomic, retain) TLInputPeer *send_as;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_createForumTopic$messages_createForumTopic : TLRPCmessages_createForumTopic


@end

#endif
