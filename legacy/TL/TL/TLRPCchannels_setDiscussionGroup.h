#ifndef TG_LEGACY_TL_TLRPCCHANNELS_SETDISCUSSIONGROUP_H
#define TG_LEGACY_TL_TLRPCCHANNELS_SETDISCUSSIONGROUP_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;

@interface TLRPCchannels_setDiscussionGroup : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *broadcast;
@property (nonatomic, retain) TLInputChannel *group;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_setDiscussionGroup$channels_setDiscussionGroup : TLRPCchannels_setDiscussionGroup


@end

#endif
