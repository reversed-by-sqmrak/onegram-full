#import "TGMenuSheetSystemSheet.h"

#import "LegacyComponents.h"
#import "TGMenuSheetController.h"

@interface TGMenuSheetController (TGMenuSheetSystemSheet)
- (void)og_compat_systemSheetWillDismissManually:(bool)manual;
- (void)og_compat_systemSheetDidDismissManually:(bool)manual queuedItemViews:(NSArray *)queuedItemViews completion:(void (^)(void))completion;
@end

@interface TGMenuSheetSystemSheet ()
{
    TGMenuSheetController *_owner;
    NSDictionary *_buttonItems;
    NSArray *_queuedItemViews;
    bool _hasQueuedItemViews;
    bool _selecting;
    bool _manualDismiss;
    void (^_dismissCompletion)(void);
    UIActionSheet *_sheet;
}
@end

@implementation TGMenuSheetSystemSheet

- (instancetype)initWithOwner:(TGMenuSheetController *)owner title:(NSString *)title itemViews:(NSArray *)itemViews
{
    self = [super init];
    if (self != nil)
    {
        _owner = owner;
        _sheet = [[UIActionSheet alloc] initWithTitle:title delegate:(id<UIActionSheetDelegate>)self cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
        
        NSMutableDictionary *buttonItems = [[NSMutableDictionary alloc] init];
        for (id itemView in itemViews)
        {
            if (![itemView isKindOfClass:[TGMenuSheetButtonItemView class]])
                continue;
            
            TGMenuSheetButtonItemView *buttonItem = (TGMenuSheetButtonItemView *)itemView;
            NSInteger buttonIndex = [_sheet addButtonWithTitle:buttonItem.title];
            buttonItems[@(buttonIndex)] = buttonItem;
            if (buttonItem.buttonType == TGMenuSheetButtonTypeDestructive)
                [_sheet setDestructiveButtonIndex:buttonIndex];
            else if (buttonItem.buttonType == TGMenuSheetButtonTypeCancel)
                [_sheet setCancelButtonIndex:buttonIndex];
        }
        _buttonItems = buttonItems;
        
        if (_sheet.cancelButtonIndex <= -1)
        {
            NSInteger cancelButtonIndex = [_sheet addButtonWithTitle:TGLocalized(@"Common.Cancel")];
            [_sheet setCancelButtonIndex:cancelButtonIndex];
        }
    }
    return self;
}

- (void)dealloc
{
    [_sheet setDelegate:nil];
}

- (void)queueItemViews:(NSArray *)itemViews
{
    _queuedItemViews = [itemViews copy];
    _hasQueuedItemViews = true;
}

- (void)dismissManually:(bool)manual animated:(bool)animated completion:(void (^)(void))completion
{
    if (!_selecting)
    {
        _manualDismiss = manual;
        _dismissCompletion = [completion copy];
        [_sheet dismissWithClickedButtonIndex:_sheet.cancelButtonIndex animated:animated];
    }
}

- (bool)dismissIsManualForButtonIndex:(int)buttonIndex
{
    if (!_manualDismiss)
        return _sheet.cancelButtonIndex == buttonIndex;
    return true;
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    TGMenuSheetButtonItemView *itemView = _buttonItems[@(buttonIndex)];
    if (itemView != nil)
    {
        _selecting = true;
        if (itemView.action != nil)
            itemView.action();
        _selecting = false;
    }
}

- (void)actionSheet:(UIActionSheet *)actionSheet willDismissWithButtonIndex:(NSInteger)buttonIndex
{
    if (!_hasQueuedItemViews)
        [_owner og_compat_systemSheetWillDismissManually:[self dismissIsManualForButtonIndex:(int)buttonIndex]];
}

- (void)actionSheet:(UIActionSheet *)actionSheet didDismissWithButtonIndex:(NSInteger)buttonIndex
{
    TGMenuSheetController *owner = _owner;
    bool manual = [self dismissIsManualForButtonIndex:(int)buttonIndex];
    NSArray *queuedItemViews = _hasQueuedItemViews ? _queuedItemViews : nil;
    void (^dismissCompletion)(void) = _dismissCompletion;
    [_sheet setDelegate:nil];
    _owner = nil;
    _dismissCompletion = nil;
    [owner og_compat_systemSheetDidDismissManually:manual queuedItemViews:queuedItemViews completion:dismissCompletion];
}

@end
