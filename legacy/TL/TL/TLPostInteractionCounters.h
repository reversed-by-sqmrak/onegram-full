#ifndef TG_LEGACY_TL_TLPOSTINTERACTIONCOUNTERS_H
#define TG_LEGACY_TL_TLPOSTINTERACTIONCOUNTERS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLPostInteractionCounters : NSObject <TLObject>


@end

@interface TLPostInteractionCounters$postInteractionCountersMessage : TLPostInteractionCounters

@property (nonatomic) int32_t msg_id;
@property (nonatomic) int32_t views;
@property (nonatomic) int32_t forwards;
@property (nonatomic) int32_t reactions;

@end

@interface TLPostInteractionCounters$postInteractionCountersStory : TLPostInteractionCounters

@property (nonatomic) int32_t story_id;
@property (nonatomic) int32_t views;
@property (nonatomic) int32_t forwards;
@property (nonatomic) int32_t reactions;

@end

#endif
