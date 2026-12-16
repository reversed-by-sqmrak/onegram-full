#ifndef TG_LEGACY_TL_TLRPCPHONE_GETGROUPPARTICIPANTS_H
#define TG_LEGACY_TL_TLRPCPHONE_GETGROUPPARTICIPANTS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLphone_GroupParticipants;

@interface TLRPCphone_getGroupParticipants : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic, retain) NSArray *ids;
@property (nonatomic, retain) NSArray *sources;
@property (nonatomic, retain) NSString *offset;
@property (nonatomic) int32_t limit;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_getGroupParticipants$phone_getGroupParticipants : TLRPCphone_getGroupParticipants


@end

#endif
