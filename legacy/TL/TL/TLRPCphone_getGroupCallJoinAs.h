#ifndef TG_LEGACY_TL_TLRPCPHONE_GETGROUPCALLJOINAS_H
#define TG_LEGACY_TL_TLRPCPHONE_GETGROUPCALLJOINAS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLphone_JoinAsPeers;

@interface TLRPCphone_getGroupCallJoinAs : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_getGroupCallJoinAs$phone_getGroupCallJoinAs : TLRPCphone_getGroupCallJoinAs


@end

#endif
