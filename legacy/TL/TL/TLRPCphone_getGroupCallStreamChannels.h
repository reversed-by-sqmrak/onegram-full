#ifndef TG_LEGACY_TL_TLRPCPHONE_GETGROUPCALLSTREAMCHANNELS_H
#define TG_LEGACY_TL_TLRPCPHONE_GETGROUPCALLSTREAMCHANNELS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLphone_GroupCallStreamChannels;

@interface TLRPCphone_getGroupCallStreamChannels : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_getGroupCallStreamChannels$phone_getGroupCallStreamChannels : TLRPCphone_getGroupCallStreamChannels


@end

#endif
