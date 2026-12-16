#ifndef TG_LEGACY_TL_TLRPCMESSAGES_EDITCHATCREATOR_H
#define TG_LEGACY_TL_TLRPCMESSAGES_EDITCHATCREATOR_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputCheckPasswordSRP;
@class TLInputPeer;
@class TLInputUser;
@class TLUpdates;

@interface TLRPCmessages_editChatCreator : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) TLInputUser *user_id;
@property (nonatomic, retain) TLInputCheckPasswordSRP *password;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_editChatCreator$messages_editChatCreator : TLRPCmessages_editChatCreator


@end

#endif
