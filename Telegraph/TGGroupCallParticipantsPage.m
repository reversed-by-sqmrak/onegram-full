#import "TGGroupCallParticipantsPage.h"

@interface TGGroupCallParticipantsPage ()

@property (nonatomic, strong) NSArray *participants;
@property (nonatomic, strong) NSString *nextOffset;
@property (nonatomic) int32_t totalCount;
@property (nonatomic) int32_t version;

@end

@implementation TGGroupCallParticipantsPage

- (instancetype)initWithParticipants:(NSArray *)participants nextOffset:(NSString *)nextOffset totalCount:(int32_t)totalCount version:(int32_t)version
{
    self = [super init];
    if (self != nil)
    {
        _participants = participants != nil ? participants : @[];
        _nextOffset = nextOffset != nil ? nextOffset : @"";
        _totalCount = totalCount;
        _version = version;
    }
    return self;
}

@end
