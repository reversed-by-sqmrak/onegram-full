#import "TGGroupCallVideoDescription.h"

#import "TL/TLMetaScheme.h"
#import "TGGroupCallSourceGroup.h"

@interface TGGroupCallVideoDescription ()

@property (nonatomic) uint32_t audioSsrc;
@property (nonatomic, strong) NSArray *sourceGroups;
@property (nonatomic, strong) NSString *endpointId;
@property (nonatomic) bool isPaused;

@end

@implementation TGGroupCallVideoDescription

+ (TGGroupCallVideoDescription *)descriptionWithVideo:(TLGroupCallParticipantVideo *)video
{
    if (video == nil || video.endpoint.length == 0)
        return nil;

    TGGroupCallVideoDescription *description = [[TGGroupCallVideoDescription alloc] init];
    description.endpointId = video.endpoint;

    NSMutableArray *sourceGroups = [[NSMutableArray alloc] init];
    for (id sourceGroup in video.source_groups)
    {
        if ([sourceGroup isKindOfClass:[TLGroupCallParticipantVideoSourceGroup class]])
        {
            TLGroupCallParticipantVideoSourceGroup *concreteSourceGroup = (TLGroupCallParticipantVideoSourceGroup *)sourceGroup;
            TGGroupCallSourceGroup *group = [[TGGroupCallSourceGroup alloc] initWithSemantics:concreteSourceGroup.semantics sources:concreteSourceGroup.sources];
            [sourceGroups addObject:group];
        }
    }
    description.sourceGroups = sourceGroups;
    description.isPaused = (video.flags & 1) != 0;
    description.audioSsrc = (video.flags & 2) != 0 ? (uint32_t)video.audio_source : 0;
    return description;
}

@end
