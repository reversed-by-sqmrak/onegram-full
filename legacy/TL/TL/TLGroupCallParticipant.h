#ifndef TG_LEGACY_TL_TLGROUPCALLPARTICIPANT_H
#define TG_LEGACY_TL_TLGROUPCALLPARTICIPANT_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLGroupCallParticipantVideo;
@class TLPeer;

@interface TLGroupCallParticipant : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLPeer *peer;
@property (nonatomic) int32_t date;
@property (nonatomic) int32_t active_date;
@property (nonatomic) int32_t source;
@property (nonatomic) int32_t volume;
@property (nonatomic, retain) NSString *about;
@property (nonatomic) int64_t raise_hand_rating;
@property (nonatomic, retain) TLGroupCallParticipantVideo *video;
@property (nonatomic, retain) TLGroupCallParticipantVideo *presentation;
@property (nonatomic) int64_t paid_stars_total;

@end

@interface TLGroupCallParticipant$groupCallParticipant : TLGroupCallParticipant


@end

#endif
