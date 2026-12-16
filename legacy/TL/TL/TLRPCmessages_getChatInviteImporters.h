#ifndef TG_LEGACY_TL_TLRPCMESSAGES_GETCHATINVITEIMPORTERS_H
#define TG_LEGACY_TL_TLRPCMESSAGES_GETCHATINVITEIMPORTERS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLInputUser;
@class TLmessages_ChatInviteImporters;

@interface TLRPCmessages_getChatInviteImporters : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSString *link;
@property (nonatomic, retain) NSString *q;
@property (nonatomic) int32_t offset_date;
@property (nonatomic, retain) TLInputUser *offset_user;
@property (nonatomic) int32_t limit;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_getChatInviteImporters$messages_getChatInviteImporters : TLRPCmessages_getChatInviteImporters


@end

#endif
