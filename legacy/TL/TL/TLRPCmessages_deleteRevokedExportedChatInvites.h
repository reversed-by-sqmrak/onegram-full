#ifndef TG_LEGACY_TL_TLRPCMESSAGES_DELETEREVOKEDEXPORTEDCHATINVITES_H
#define TG_LEGACY_TL_TLRPCMESSAGES_DELETEREVOKEDEXPORTEDCHATINVITES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLInputUser;

@interface TLRPCmessages_deleteRevokedExportedChatInvites : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) TLInputUser *admin_id;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_deleteRevokedExportedChatInvites$messages_deleteRevokedExportedChatInvites : TLRPCmessages_deleteRevokedExportedChatInvites


@end

#endif
