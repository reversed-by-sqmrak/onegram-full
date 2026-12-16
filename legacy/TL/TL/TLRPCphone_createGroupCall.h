#ifndef TG_LEGACY_TL_TLRPCPHONE_CREATEGROUPCALL_H
#define TG_LEGACY_TL_TLRPCPHONE_CREATEGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLUpdates;

@interface TLRPCphone_createGroupCall : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t random_id;
@property (nonatomic, retain) NSString *title;
@property (nonatomic) int32_t schedule_date;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_createGroupCall$phone_createGroupCall : TLRPCphone_createGroupCall


@end

#endif
