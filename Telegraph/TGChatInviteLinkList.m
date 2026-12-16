#import "TGChatInviteLinkList.h"

@implementation TGChatInviteLinkList

- (instancetype)initWithCount:(int32_t)count links:(NSArray *)links
{
    self = [super init];
    if (self != nil)
    {
        _count = count;
        _links = links;
    }
    return self;
}

@end
