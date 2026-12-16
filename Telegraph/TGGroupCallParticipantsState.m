#import "TGGroupCallParticipantsState.h"

#import "TGGroupCallParticipant.h"
#import "TGGroupCallVideoDescription.h"

@interface TGGroupCallParticipantsState ()

@property (nonatomic, strong) NSArray *participants;
@property (nonatomic) int32_t totalCount;
@property (nonatomic) int32_t version;
@property (nonatomic) bool hasMore;

@end

@implementation TGGroupCallParticipantsState

- (instancetype)initWithParticipants:(NSArray *)participants totalCount:(int32_t)totalCount version:(int32_t)version hasMore:(bool)hasMore
{
    self = [super init];
    if (self != nil)
    {
        _participants = participants;
        _totalCount = totalCount;
        _version = version;
        _hasMore = hasMore;
    }
    return self;
}

- (TGGroupCallParticipant *)participantWithPeerId:(int64_t)peerId
{
    for (TGGroupCallParticipant *participant in _participants)
    {
        if (participant.peerId == peerId)
            return participant;
    }
    return nil;
}

- (TGGroupCallParticipant *)participantWithSsrc:(uint32_t)ssrc
{
    for (TGGroupCallParticipant *participant in _participants)
    {
        if (participant.ssrc == ssrc)
            return participant;
        TGGroupCallVideoDescription *presentation = participant.presentation;
        if (presentation != nil && presentation.audioSsrc == ssrc)
            return participant;
    }
    return nil;
}

@end
