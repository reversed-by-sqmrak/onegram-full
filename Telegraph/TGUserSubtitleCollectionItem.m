#import "TGUserSubtitleCollectionItem.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGUserSubtitleCollectionItemView.h"

@implementation TGUserSubtitleCollectionItem

- (instancetype)initWithUser:(TGUser *)user subtitle:(NSString *)subtitle selected:(void (^)(void))selected
{
    self = [super init];
    if (self != nil)
    {
        _user = user;
        _subtitle = subtitle;
        _selected = [selected copy];
        self.deselectAutomatically = true;
        self.selectable = _selected != nil;
        self.highlightable = _selected != nil;
    }
    return self;
}

- (Class)itemViewClass
{
    return [TGUserSubtitleCollectionItemView class];
}

- (CGSize)itemSizeForContainerSize:(CGSize)containerSize
{
    if (_comment.length != 0)
    {
        CGSize size = [_comment sizeWithFont:TGSystemFontOfSize(14.0f) constrainedToSize:CGSizeMake(MAX(0.0f, containerSize.width - 109.0f), 60.0f) lineBreakMode:NSLineBreakByWordWrapping];
        return CGSizeMake(containerSize.width, ceilf(size.height) + 56.0f);
    }
    return CGSizeMake(containerSize.width, 58.0f);
}

- (void)bindView:(TGCollectionItemView *)view
{
    [super bindView:view];

    [(TGUserSubtitleCollectionItemView *)view setUser:_user subtitle:_subtitle comment:_comment showsDisclosure:_showsDisclosure];
}

- (void)itemSelected:(id)__unused actionTarget
{
    if (_selected != nil)
        _selected();
}

@end
