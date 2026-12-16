#import "TGPeerColorPickerCollectionItem.h"

#import "TGPeerColorOption.h"
#import "TGPeerColorPickerCollectionItemView.h"

@implementation TGPeerColorPickerCollectionItem

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        self.selectable = false;
        self.highlightable = false;
        _selectedColorId = -1;
    }
    return self;
}

- (Class)itemViewClass
{
    return [TGPeerColorPickerCollectionItemView class];
}

- (NSArray *)visibleOptions
{
    NSMutableArray *result = [[NSMutableArray alloc] init];
    for (TGPeerColorOption *option in _options)
    {
        if (!option.hidden || option.colorId == _selectedColorId)
            [result addObject:option];
    }
    return result;
}

- (CGSize)itemSizeForContainerSize:(CGSize)containerSize
{
    return CGSizeMake(containerSize.width, [TGPeerColorPickerCollectionItemView heightForOptionCount:[self visibleOptions].count width:containerSize.width]);
}

- (void)bindView:(TGCollectionItemView *)view
{
    [super bindView:view];
    
    TGPeerColorPickerCollectionItemView *colorView = (TGPeerColorPickerCollectionItemView *)view;
    __weak TGPeerColorPickerCollectionItem *weakSelf = self;
    colorView.optionSelected = ^(TGPeerColorOption *option)
    {
        __strong TGPeerColorPickerCollectionItem *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_optionSelected != nil)
            strongSelf->_optionSelected(option);
    };
    [colorView setOptions:[self visibleOptions] selectedColorId:_selectedColorId currentLevel:_currentLevel broadcast:_broadcast];
}

- (void)unbindView
{
    [(TGPeerColorPickerCollectionItemView *)self.boundView setOptionSelected:nil];
    [super unbindView];
}

- (void)setSelectedColorId:(int)selectedColorId
{
    _selectedColorId = selectedColorId;
    [(TGPeerColorPickerCollectionItemView *)self.boundView setOptions:[self visibleOptions] selectedColorId:_selectedColorId currentLevel:_currentLevel broadcast:_broadcast];
}

@end
