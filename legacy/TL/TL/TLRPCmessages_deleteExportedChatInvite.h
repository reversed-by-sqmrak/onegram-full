#ifndef TG_LEGACY_TL_TLRPCMESSAGES_DELETEEXPORTEDCHATINVITE_H
#define TG_LEGACY_TL_TLRPCMESSAGES_DELETEEXPORTEDCHATINVITE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TLRPCmessages_deleteExportedChatInvite : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSString *link;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_deleteExportedChatInvite$messages_deleteExportedChatInvite : TLRPCmessages_deleteExportedChatInvite


@end

#endif
