#import "TGChatInviteImporterList.h"

@implementation TGChatInviteImporterList

- (instancetype)initWithCount:(int32_t)count importers:(NSArray *)importers
{
    self = [super init];
    if (self != nil)
    {
        _count = count;
        _importers = importers;
    }
    return self;
}

@end
