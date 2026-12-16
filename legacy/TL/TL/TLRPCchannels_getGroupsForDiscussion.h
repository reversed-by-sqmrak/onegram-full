#ifndef TG_LEGACY_TL_TLRPCCHANNELS_GETGROUPSFORDISCUSSION_H
#define TG_LEGACY_TL_TLRPCCHANNELS_GETGROUPSFORDISCUSSION_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLmessages_Chats;

@interface TLRPCchannels_getGroupsForDiscussion : TLMetaRpc


- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_getGroupsForDiscussion$channels_getGroupsForDiscussion : TLRPCchannels_getGroupsForDiscussion


@end

#endif
