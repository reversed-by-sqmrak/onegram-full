#ifndef TG_LEGACY_TL_TLRPCMESSAGES_GETADMINSWITHINVITES_H
#define TG_LEGACY_TL_TLRPCMESSAGES_GETADMINSWITHINVITES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLmessages_ChatAdminsWithInvites;

@interface TLRPCmessages_getAdminsWithInvites : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_getAdminsWithInvites$messages_getAdminsWithInvites : TLRPCmessages_getAdminsWithInvites


@end

#endif
