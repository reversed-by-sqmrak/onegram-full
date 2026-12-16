#ifndef TG_LEGACY_TL_TLRPCMESSAGES_SETCHATAVAILABLEREACTIONS_H
#define TG_LEGACY_TL_TLRPCMESSAGES_SETCHATAVAILABLEREACTIONS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLChatReactions;
@class TLInputPeer;
@class TLUpdates;

@interface TLRPCmessages_setChatAvailableReactions : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) TLChatReactions *available_reactions;
@property (nonatomic) int32_t reactions_limit;
@property (nonatomic) bool paid_enabled;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_setChatAvailableReactions$messages_setChatAvailableReactions : TLRPCmessages_setChatAvailableReactions


@end

#endif
