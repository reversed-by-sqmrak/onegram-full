#ifndef TG_LEGACY_TL_TLRPCPHONE_LEAVEGROUPCALL_H
#define TG_LEGACY_TL_TLRPCPHONE_LEAVEGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLUpdates;

@interface TLRPCphone_leaveGroupCall : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic) int32_t source;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_leaveGroupCall$phone_leaveGroupCall : TLRPCphone_leaveGroupCall


@end

#endif
