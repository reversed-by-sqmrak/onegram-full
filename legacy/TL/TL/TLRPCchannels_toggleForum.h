#ifndef TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEFORUM_H
#define TG_LEGACY_TL_TLRPCCHANNELS_TOGGLEFORUM_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;
@class TLUpdates;

@interface TLRPCchannels_toggleForum : TLMetaRpc

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) bool enabled;
@property (nonatomic) bool tabs;
@property (nonatomic) bool sidebar;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCchannels_toggleForum$channels_toggleForum : TLRPCchannels_toggleForum


@end

#endif
