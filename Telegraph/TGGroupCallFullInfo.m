#import "TGGroupCallFullInfo.h"

#import "TGGroupCallInfo.h"
#import "TGGroupCallParticipantsPage.h"

@interface TGGroupCallFullInfo ()

@property (nonatomic, strong) TGGroupCallInfo *info;
@property (nonatomic, strong) TGGroupCallParticipantsPage *participants;

@end

@implementation TGGroupCallFullInfo

- (instancetype)initWithInfo:(TGGroupCallInfo *)info participants:(TGGroupCallParticipantsPage *)participants
{
    self = [super init];
    if (self != nil)
    {
        _info = info;
        _participants = participants;
    }
    return self;
}

@end
