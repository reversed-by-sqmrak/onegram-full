#ifndef TG_LEGACY_TL_TLRPCPHONE_GETGROUPCALL_H
#define TG_LEGACY_TL_TLRPCPHONE_GETGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLphone_GroupCall;

@interface TLRPCphone_getGroupCall : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic) int32_t limit;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_getGroupCall$phone_getGroupCall : TLRPCphone_getGroupCall


@end

#endif
