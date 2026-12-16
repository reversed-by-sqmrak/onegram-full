#ifndef TG_LEGACY_TL_TLRPCPHONE_EXPORTGROUPCALLINVITE_H
#define TG_LEGACY_TL_TLRPCPHONE_EXPORTGROUPCALLINVITE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLphone_ExportedGroupCallInvite;

@interface TLRPCphone_exportGroupCallInvite : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputGroupCall *call;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_exportGroupCallInvite$phone_exportGroupCallInvite : TLRPCphone_exportGroupCallInvite


@end

#endif
