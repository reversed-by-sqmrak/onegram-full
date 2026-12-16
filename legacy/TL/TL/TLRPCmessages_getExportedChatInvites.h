#ifndef TG_LEGACY_TL_TLRPCMESSAGES_GETEXPORTEDCHATINVITES_H
#define TG_LEGACY_TL_TLRPCMESSAGES_GETEXPORTEDCHATINVITES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLInputUser;
@class TLmessages_ExportedChatInvites;

@interface TLRPCmessages_getExportedChatInvites : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) TLInputUser *admin_id;
@property (nonatomic) int32_t offset_date;
@property (nonatomic, retain) NSString *offset_link;
@property (nonatomic) int32_t limit;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_getExportedChatInvites$messages_getExportedChatInvites : TLRPCmessages_getExportedChatInvites


@end

#endif
