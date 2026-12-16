#ifndef TG_LEGACY_TL_TLRPCPHONE_SAVEDEFAULTGROUPCALLJOINAS_H
#define TG_LEGACY_TL_TLRPCPHONE_SAVEDEFAULTGROUPCALLJOINAS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TLRPCphone_saveDefaultGroupCallJoinAs : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) TLInputPeer *join_as;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_saveDefaultGroupCallJoinAs$phone_saveDefaultGroupCallJoinAs : TLRPCphone_saveDefaultGroupCallJoinAs


@end

#endif
