#ifndef TG_LEGACY_TL_TLRPCMESSAGES_HIDEALLCHATJOINREQUESTS_H
#define TG_LEGACY_TL_TLRPCMESSAGES_HIDEALLCHATJOINREQUESTS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLUpdates;

@interface TLRPCmessages_hideAllChatJoinRequests : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSString *link;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_hideAllChatJoinRequests$messages_hideAllChatJoinRequests : TLRPCmessages_hideAllChatJoinRequests


@end

#endif
