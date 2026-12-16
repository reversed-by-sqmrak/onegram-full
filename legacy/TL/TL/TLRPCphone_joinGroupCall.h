#ifndef TG_LEGACY_TL_TLRPCPHONE_JOINGROUPCALL_H
#define TG_LEGACY_TL_TLRPCPHONE_JOINGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLDataJSON;
@class TLInputGroupCall;
@class TLInputPeer;
@class TLUpdates;
@class TLint256;

@interface TLRPCphone_joinGroupCall : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic, retain) TLInputPeer *join_as;
@property (nonatomic, retain) NSString *invite_hash;
@property (nonatomic, retain) TLint256 *public_key;
@property (nonatomic, retain) NSData *block;
@property (nonatomic, retain) TLDataJSON *params;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_joinGroupCall$phone_joinGroupCall : TLRPCphone_joinGroupCall


@end

#endif
