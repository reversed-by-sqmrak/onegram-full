#ifndef TG_LEGACY_TL_TLRPCPHONE_INVITETOGROUPCALL_H
#define TG_LEGACY_TL_TLRPCPHONE_INVITETOGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLUpdates;

@interface TLRPCphone_inviteToGroupCall : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic, retain) NSArray *users;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_inviteToGroupCall$phone_inviteToGroupCall : TLRPCphone_inviteToGroupCall


@end

#endif
