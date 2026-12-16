#ifndef TG_LEGACY_TL_TLRPCMESSAGES_EDITEXPORTEDCHATINVITE_H
#define TG_LEGACY_TL_TLRPCMESSAGES_EDITEXPORTEDCHATINVITE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLmessages_ExportedChatInvite;

@interface TLRPCmessages_editExportedChatInvite : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSString *link;
@property (nonatomic) int32_t expire_date;
@property (nonatomic) int32_t usage_limit;
@property (nonatomic) bool request_needed;
@property (nonatomic, retain) NSString *title;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_editExportedChatInvite$messages_editExportedChatInvite : TLRPCmessages_editExportedChatInvite


@end

#endif
