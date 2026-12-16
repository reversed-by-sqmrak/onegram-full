#ifndef TG_LEGACY_TL_TLRPCPHONE_STARTSCHEDULEDGROUPCALL_H
#define TG_LEGACY_TL_TLRPCPHONE_STARTSCHEDULEDGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLUpdates;

@interface TLRPCphone_startScheduledGroupCall : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_startScheduledGroupCall$phone_startScheduledGroupCall : TLRPCphone_startScheduledGroupCall


@end

#endif
