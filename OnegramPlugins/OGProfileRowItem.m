#import "OGProfileRowItem.h"

#if OG_PLUGINS_AVAILABLE

#import "OGProfileRowView.h"

@implementation OGProfileRowItem

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        self.selectable = false;
        self.transparent = true;
    }
    return self;
}

- (Class)itemViewClass
{
    return [OGProfileRowView class];
}

- (CGSize)itemSizeForContainerSize:(CGSize)containerSize
{
    id heightValue = [self.rowData objectForKeyedSubscript:@"height"];
    float height = 52.0f;
    if ([heightValue isKindOfClass:[NSNumber class]])
        height = (float)[heightValue doubleValue];
    height = MIN(height, 1600.0f);
    if (height < 12.0f)
        height = 12.0f;
    return CGSizeMake(containerSize.width, height);
}

- (void)bindView:(TGCollectionItemView *)view
{
    [super bindView:view];
    [(OGProfileRowView *)view renderRow:self];
}

- (void)unbindView
{
    OGProfileRowView *view = (OGProfileRowView *)[self boundView];
    [view prepareForReuse];
    [view setProfileItem:nil];
    [super unbindView];
}

@end

#endif
