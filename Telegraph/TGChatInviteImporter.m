#import "TGChatInviteImporter.h"

#import "TLChatInviteImporter.h"

@implementation TGChatInviteImporter

- (instancetype)initWithTL:(TLChatInviteImporter *)importer
{
    self = [super init];
    if (self != nil)
    {
        _userId = importer.user_id;
        _date = importer.date;
        _about = importer.about;
        _approvedBy = importer.approved_by;
        _requested = (importer.flags & 1) != 0;
        _viaChatlist = (importer.flags & 8) != 0;
    }
    return self;
}

@end
