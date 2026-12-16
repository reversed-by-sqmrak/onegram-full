#ifndef TG_LEGACY_TL_TLRPCMESSAGES_GETEXPORTEDCHATINVITE_H
#define TG_LEGACY_TL_TLRPCMESSAGES_GETEXPORTEDCHATINVITE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLmessages_ExportedChatInvite;

@interface TLRPCmessages_getExportedChatInvite : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSString *link;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_getExportedChatInvite$messages_getExportedChatInvite : TLRPCmessages_getExportedChatInvite


@end

#endif
