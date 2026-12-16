#import "TGGroupCallSummary.h"

#import "TGGroupCallInfo.h"

@interface TGGroupCallSummary ()

@property (nonatomic) int64_t peerId;
@property (nonatomic, strong) TGGroupCallInfo *info;
@property (nonatomic, strong) NSArray *topParticipantPeerIds;

@end

@implementation TGGroupCallSummary

- (instancetype)initWithPeerId:(int64_t)peerId info:(TGGroupCallInfo *)info topParticipantPeerIds:(NSArray *)topParticipantPeerIds
{
    self = [super init];
    if (self != nil)
    {
        _peerId = peerId;
        _info = info;
        _topParticipantPeerIds = topParticipantPeerIds != nil ? topParticipantPeerIds : @[];
    }
    return self;
}

@end
