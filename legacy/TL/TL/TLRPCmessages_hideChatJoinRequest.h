#ifndef TG_LEGACY_TL_TLRPCMESSAGES_HIDECHATJOINREQUEST_H
#define TG_LEGACY_TL_TLRPCMESSAGES_HIDECHATJOINREQUEST_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLInputUser;
@class TLUpdates;

@interface TLRPCmessages_hideChatJoinRequest : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) TLInputUser *user_id;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_hideChatJoinRequest$messages_hideChatJoinRequest : TLRPCmessages_hideChatJoinRequest


@end

#endif
