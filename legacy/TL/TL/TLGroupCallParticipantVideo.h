#ifndef TG_LEGACY_TL_TLGROUPCALLPARTICIPANTVIDEO_H
#define TG_LEGACY_TL_TLGROUPCALLPARTICIPANTVIDEO_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLGroupCallParticipantVideo : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) NSString *endpoint;
@property (nonatomic, retain) NSArray *source_groups;
@property (nonatomic) int32_t audio_source;

@end

@interface TLGroupCallParticipantVideo$groupCallParticipantVideo : TLGroupCallParticipantVideo


@end

#endif
