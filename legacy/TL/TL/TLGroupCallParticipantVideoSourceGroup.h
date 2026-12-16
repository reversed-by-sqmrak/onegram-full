#ifndef TG_LEGACY_TL_TLGROUPCALLPARTICIPANTVIDEOSOURCEGROUP_H
#define TG_LEGACY_TL_TLGROUPCALLPARTICIPANTVIDEOSOURCEGROUP_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLGroupCallParticipantVideoSourceGroup : NSObject <TLObject>

@property (nonatomic, retain) NSString *semantics;
@property (nonatomic, retain) NSArray *sources;

@end

@interface TLGroupCallParticipantVideoSourceGroup$groupCallParticipantVideoSourceGroup : TLGroupCallParticipantVideoSourceGroup


@end

#endif
