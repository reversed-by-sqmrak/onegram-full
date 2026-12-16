#import "TGStarGiftCollection.h"

@implementation TGStarGiftCollection

- (instancetype)initWithCollectionId:(int)collectionId title:(NSString *)title giftsCount:(int)giftsCount
{
    self = [super init];
    if (self != nil)
    {
        _collectionId = collectionId;
        _title = title != nil ? title : @"";
        _giftsCount = giftsCount;
    }
    return self;
}

@end
