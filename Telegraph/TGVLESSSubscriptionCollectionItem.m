#import "TGVLESSSubscriptionCollectionItem.h"

#import "TGVLESSSubscriptionCollectionItemView.h"

@implementation TGVLESSSubscriptionCollectionItem

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        self.deselectAutomatically = true;
        self.selectable = false;
        self.highlightable = false;
        _trafficProgress = -1.0f;
    }
    return self;
}

- (void)setPressed:(void (^)(void))pressed
{
    _pressed = [pressed copy];
    self.selectable = _pressed != nil;
    self.highlightable = _pressed != nil;
}

- (void)itemSelected:(id)__unused actionTarget
{
    if (_pressed != nil)
        _pressed();
}

- (Class)itemViewClass
{
    return [TGVLESSSubscriptionCollectionItemView class];
}

- (CGSize)itemSizeForContainerSize:(CGSize)containerSize
{
    return [self itemSizeForContainerSize:containerSize safeAreaInset:UIEdgeInsetsZero];
}

- (CGSize)itemSizeForContainerSize:(CGSize)containerSize safeAreaInset:(UIEdgeInsets)safeAreaInset
{
    CGFloat width = [TGVLESSSubscriptionCollectionItemView contentWidthForWidth:containerSize.width safeAreaInset:safeAreaInset];
    return CGSizeMake(containerSize.width, [TGVLESSSubscriptionCollectionItemView heightForItem:self width:width]);
}

- (void)bindView:(TGCollectionItemView *)view
{
    [super bindView:view];

    [(TGVLESSSubscriptionCollectionItemView *)view setItem:self];
}

@end
