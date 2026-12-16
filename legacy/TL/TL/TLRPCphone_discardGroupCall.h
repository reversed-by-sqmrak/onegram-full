#ifndef TG_LEGACY_TL_TLRPCPHONE_DISCARDGROUPCALL_H
#define TG_LEGACY_TL_TLRPCPHONE_DISCARDGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLUpdates;

@interface TLRPCphone_discardGroupCall : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_discardGroupCall$phone_discardGroupCall : TLRPCphone_discardGroupCall


@end

#endif
