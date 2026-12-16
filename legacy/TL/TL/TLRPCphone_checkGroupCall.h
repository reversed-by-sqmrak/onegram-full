#ifndef TG_LEGACY_TL_TLRPCPHONE_CHECKGROUPCALL_H
#define TG_LEGACY_TL_TLRPCPHONE_CHECKGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;

@interface TLRPCphone_checkGroupCall : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic, retain) NSArray *sources;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_checkGroupCall$phone_checkGroupCall : TLRPCphone_checkGroupCall


@end

#endif
