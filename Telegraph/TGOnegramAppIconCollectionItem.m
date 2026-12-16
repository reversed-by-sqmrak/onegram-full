#import "TGOnegramAppIconCollectionItem.h"

#import "TGOnegramAppIcon.h"
#import "TGOnegramAppIconCollectionItemView.h"

@implementation TGOnegramAppIconCollectionItem

- (instancetype)initWithIcon:(TGOnegramAppIcon *)icon
{
    self = [super init];
    if (self != nil)
    {
        _icon = icon;
        self.deselectAutomatically = true;
    }
    return self;
}

- (Class)itemViewClass
{
    return [TGOnegramAppIconCollectionItemView class];
}

- (CGSize)itemSizeForContainerSize:(CGSize)containerSize
{
    return CGSizeMake(containerSize.width, 77.0f);
}

- (void)bindView:(TGCollectionItemView *)view
{
    [super bindView:view];

    TGOnegramAppIconCollectionItemView *itemView = (TGOnegramAppIconCollectionItemView *)view;
    [itemView setIconImage:_icon.previewImage];
    [itemView setTitle:_icon.year subtitle:_subtitle];
    [itemView setIsChecked:_isChecked];
}

- (void)itemSelected:(id)__unused actionTarget
{
    if (_pressed != nil)
        _pressed(self);
}

- (void)setSubtitle:(NSString *)subtitle
{
    _subtitle = subtitle;

    if ([self boundView] != nil)
        [(TGOnegramAppIconCollectionItemView *)self.boundView setTitle:_icon.year subtitle:_subtitle];
}

- (void)setIsChecked:(bool)isChecked
{
    _isChecked = isChecked;

    if ([self boundView] != nil)
        [(TGOnegramAppIconCollectionItemView *)self.boundView setIsChecked:_isChecked];
}

@end
