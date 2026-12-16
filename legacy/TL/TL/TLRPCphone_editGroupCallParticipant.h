#ifndef TG_LEGACY_TL_TLRPCPHONE_EDITGROUPCALLPARTICIPANT_H
#define TG_LEGACY_TL_TLRPCPHONE_EDITGROUPCALLPARTICIPANT_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLInputPeer;
@class TLUpdates;

@interface TLRPCphone_editGroupCallParticipant : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic, retain) TLInputPeer *participant;
@property (nonatomic) bool muted;
@property (nonatomic) int32_t volume;
@property (nonatomic) bool raise_hand;
@property (nonatomic) bool video_stopped;
@property (nonatomic) bool video_paused;
@property (nonatomic) bool presentation_paused;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_editGroupCallParticipant$phone_editGroupCallParticipant : TLRPCphone_editGroupCallParticipant


@end

#endif
