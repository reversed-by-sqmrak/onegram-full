#import "TGStarGiftsGridController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGProfileGridView.h"
#import "TGStarGiftTileView.h"
#import "TGStarGiftSheetView.h"
#import "TGStarGiftsSignals.h"
#import "TGStarGift.h"
#import "TGStarGiftCollection.h"
#import "TGStarGiftCollectionTitleController.h"
#import "TGActionSheet.h"
#import "TGCustomActionSheet.h"
#import "TGCustomAlertView.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"
#import "TGPresentation.h"

static const int32_t TGStarGiftsGridPageSize = 30;

@interface TGStarGiftsGridController ()
{
    int64_t _peerId;
    bool _canManage;
    NSMutableArray *_gifts;
    NSString *_nextOffset;
    bool _loading;
    bool _reachedEnd;
    TGProfileGridView *_gridView;
    UILabel *_emptyLabel;
    UIActivityIndicatorView *_activityIndicator;
    SMetaDisposable *_loadDisposable;
    int _collectionId;
    NSArray *_collections;
    UIScrollView *_tabsView;
    NSArray *_tabButtons;
    SMetaDisposable *_collectionsDisposable;
    SMetaDisposable *_actionDisposable;
    bool _selectionMode;
    NSMutableArray *_selectedGifts;
    UIBarButtonItem *_doneItem;
}

@end

@implementation TGStarGiftsGridController

- (instancetype)initWithPeerId:(int64_t)peerId canManage:(bool)canManage
{
    self = [super init];
    if (self != nil)
    {
        _peerId = peerId;
        _canManage = canManage;
        _gifts = [[NSMutableArray alloc] init];
        _loadDisposable = [[SMetaDisposable alloc] init];
        _collectionsDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];
        _collections = @[];
        _tabButtons = @[];
        [self setTitleText:TGLocalized(@"OnegramGifts.Title")];
    }
    return self;
}

- (void)dealloc
{
    [_loadDisposable dispose];
    [_collectionsDisposable dispose];
    [_actionDisposable dispose];
}

- (void)loadView
{
    [super loadView];
    TGPresentation *presentation = [TGPresentation current];
    self.view.backgroundColor = presentation.pallete.collectionMenuBackgroundColor;

    _gridView = [[TGProfileGridView alloc] initWithFrame:self.view.bounds];
    _gridView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _gridView.columns = 3;
    _gridView.tileAspect = 1.0f;
    _gridView.spacing = 10.0f;
    _gridView.gridInsets = UIEdgeInsetsMake(16.0f, 16.0f, 16.0f, 16.0f);
    _gridView.backgroundColor = presentation.pallete.collectionMenuBackgroundColor;
    __weak TGStarGiftsGridController *weakSelf = self;
    _gridView.tileFactory = ^UIView *
    {
        TGStarGiftTileView *tile = [[TGStarGiftTileView alloc] init];
        tile.presentation = [TGPresentation current];
        tile.profileStyle = true;
        tile.animated = true;
        return tile;
    };
    _gridView.configureTile = ^(UIView *tile, NSUInteger index)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf == nil || index >= strongSelf->_gifts.count)
            return;
        TGSavedStarGift *savedGift = [strongSelf->_gifts objectAtIndex:index];
        [(TGStarGiftTileView *)tile setSavedGift:savedGift];
        [strongSelf updateSelectionIndicatorForTile:tile gift:savedGift];
    };
    _gridView.tileSelected = ^(NSUInteger index)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf openGiftAtIndex:index];
    };
    _gridView.nearEnd = ^
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf loadMore];
    };
    [self.view addSubview:_gridView];

    _tabsView = [[UIScrollView alloc] initWithFrame:CGRectZero];
    _tabsView.backgroundColor = presentation.pallete.collectionMenuBackgroundColor;
    _tabsView.showsHorizontalScrollIndicator = false;
    _tabsView.showsVerticalScrollIndicator = false;
    _tabsView.alwaysBounceHorizontal = true;
    [self.view addSubview:_tabsView];

    _emptyLabel = [[UILabel alloc] init];
    _emptyLabel.backgroundColor = [UIColor clearColor];
    _emptyLabel.textColor = presentation.pallete.collectionMenuCommentColor;
    _emptyLabel.font = TGSystemFontOfSize(15.0f);
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.text = TGLocalized(@"OnegramGifts.Empty");
    _emptyLabel.hidden = true;
    [self.view addSubview:_emptyLabel];

    _activityIndicator = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _activityIndicator.hidesWhenStopped = true;
    [self.view addSubview:_activityIndicator];

    self.scrollViewsForAutomaticInsetsAdjustment = @[_gridView];
    if (![self _updateControllerInset:false])
        [self controllerInsetUpdated:UIEdgeInsetsZero];
    [self loadCollections];
    [self loadMore];
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];
    CGRect bounds = self.view.bounds;
    _emptyLabel.frame = CGRectMake(20.0f, CGFloor(bounds.size.height / 2.0f) - 12.0f, bounds.size.width - 40.0f, 24.0f);
    _activityIndicator.center = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));
    [self layoutTabs];
}

- (void)loadMore
{
    if (_loading || _reachedEnd)
        return;
    _loading = true;
    if (_gifts.count == 0)
        [_activityIndicator startAnimating];
    __weak TGStarGiftsGridController *weakSelf = self;
    [_loadDisposable setDisposable:[[[TGStarGiftsSignals savedGifts:_peerId collectionId:_collectionId offset:_nextOffset limit:TGStarGiftsGridPageSize] deliverOn:[SQueue mainQueue]] startWithNext:^(TGSavedStarGiftsPage *page)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf appendPage:page];
    } error:^(__unused id error)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_loading = false;
            [strongSelf->_activityIndicator stopAnimating];
            [strongSelf updateEmptyState];
        }
    } completed:nil]];
}

- (void)appendPage:(TGSavedStarGiftsPage *)page
{
    _loading = false;
    [_activityIndicator stopAnimating];
    [_gifts addObjectsFromArray:page.gifts];
    _nextOffset = page.nextOffset;
    if (_nextOffset.length == 0 || page.gifts.count == 0)
        _reachedEnd = true;
    _gridView.itemCount = _gifts.count;
    [_gridView reloadData];
    [self updateEmptyState];
}

- (void)updateEmptyState
{
    _emptyLabel.hidden = _gifts.count != 0 || _loading;
}

- (void)openGiftAtIndex:(NSUInteger)index
{
    if (index >= _gifts.count)
        return;
    if (_selectionMode)
    {
        [self toggleSelectionAtIndex:index];
        return;
    }
    __block TGSavedStarGift *gift = [_gifts objectAtIndex:index];
    TGStarGiftSheetView *sheet = [[TGStarGiftSheetView alloc] initWithSavedGift:gift canManage:_canManage];
    __weak TGStarGiftsGridController *weakSelf = self;
    sheet.giftUpdated = ^(TGSavedStarGift *updatedGift)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf replaceGift:gift withGift:updatedGift];
        gift = updatedGift;
    };
    sheet.giftRemoved = ^(__unused TGSavedStarGift *removedGift)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf replaceGift:gift withGift:nil];
    };
    [sheet presentFromController:self];
}

- (void)replaceGift:(TGSavedStarGift *)gift withGift:(TGSavedStarGift *)updatedGift
{
    NSUInteger index = [_gifts indexOfObjectIdenticalTo:gift];
    if (index == NSNotFound)
        return;
    if (updatedGift == nil)
        [_gifts removeObjectAtIndex:index];
    else
        [_gifts replaceObjectAtIndex:index withObject:updatedGift];
    _gridView.itemCount = _gifts.count;
    [_gridView reloadData];
    [self updateEmptyState];
    if (_giftsChanged != nil)
        _giftsChanged();
}


- (instancetype)initForSelectionWithPeerId:(int64_t)peerId collectionId:(int)collectionId title:(NSString *)title doneTitle:(NSString *)doneTitle
{
    self = [super init];
    if (self != nil)
    {
        _peerId = peerId;
        _collectionId = collectionId;
        _selectionMode = true;
        _gifts = [[NSMutableArray alloc] init];
        _selectedGifts = [[NSMutableArray alloc] init];
        _loadDisposable = [[SMetaDisposable alloc] init];
        _collectionsDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];
        _collections = @[];
        _tabButtons = @[];
        [self setTitleText:title];
        _doneItem = [[UIBarButtonItem alloc] initWithTitle:doneTitle style:UIBarButtonItemStyleDone target:self action:@selector(selectionDonePressed)];
        _doneItem.enabled = false;
        [self setRightBarButtonItem:_doneItem];
    }
    return self;
}

- (void)controllerInsetUpdated:(UIEdgeInsets)inset
{
    [super controllerInsetUpdated:inset];
    [self layoutTabs];
}

- (bool)tabsVisible
{
    if (_selectionMode)
        return false;
    if (_collections.count == 0)
        return _canManage;
    return true;
}

- (void)layoutTabs
{
    if (_tabsView == nil)
        return;
    bool visible = [self tabsVisible];
    _tabsView.hidden = !visible;
    _tabsView.frame = CGRectMake(0.0f, self.controllerInset.top, self.view.bounds.size.width, 46.0f);
    if (_gridView != nil)
    {
        UIEdgeInsets insets = _gridView.gridInsets;
        CGFloat top = visible ? 46.0f + 16.0f : 16.0f;
        if (insets.top != top)
        {
            insets.top = top;
            _gridView.gridInsets = insets;
            [_gridView reloadData];
        }
    }
}

- (NSString *)titleForTab:(int)tab
{
    if (tab == -2)
        return [@"+ " stringByAppendingString:TGLocalized(@"GiftCollections.Add")];
    if (tab == -1)
        return TGLocalized(@"GiftCollections.AllGifts");
    if (tab < 0 || tab >= (int)_collections.count)
        return @"";
    TGStarGiftCollection *collection = [_collections objectAtIndex:(NSUInteger)tab];
    if (collection.giftsCount > 0)
        return [NSString stringWithFormat:@"%@ %d", collection.title, collection.giftsCount];
    return collection.title;
}

- (bool)isTabSelected:(int)tab
{
    if (tab == -1)
        return _collectionId == 0;
    if (tab >= 0 && tab < (int)_collections.count)
        return [[_collections objectAtIndex:(NSUInteger)tab] collectionId] == _collectionId;
    return false;
}

- (void)rebuildTabs
{
    if (_tabsView == nil)
        return;
    for (UIButton *button in _tabButtons)
        [button removeFromSuperview];

    TGPresentation *presentation = [TGPresentation current];
    NSMutableArray *tabs = [NSMutableArray arrayWithObject:@(-1)];
    for (NSUInteger i = 0; i < _collections.count; i++)
        [tabs addObject:@(i)];
    if (_canManage)
        [tabs addObject:@(-2)];

    NSMutableArray *tabButtons = [[NSMutableArray alloc] init];
    CGFloat x = 12.0f;
    for (NSNumber *tabNumber in tabs)
    {
        int tab = tabNumber.intValue;
        bool selected = [self isTabSelected:tab];
        UIButton *button = [[UIButton alloc] init];
        button.tag = tab;
        button.titleLabel.font = TGMediumSystemFontOfSize(14.0f);
        [button setTitle:[self titleForTab:tab] forState:UIControlStateNormal];

        UIColor *accentColor = presentation.pallete.collectionMenuAccentColor != nil ? presentation.pallete.collectionMenuAccentColor : TGAccentColor();
        if (selected)
        {
            [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
            button.backgroundColor = accentColor;
        }
        else
        {
            if (tab == -2)
                [button setTitleColor:accentColor forState:UIControlStateNormal];
            else
                [button setTitleColor:presentation.pallete.collectionMenuTextColor forState:UIControlStateNormal];
            button.backgroundColor = [UIColor clearColor];
        }
        button.layer.cornerRadius = 15.0f;

        CGSize textSize = [[button titleForState:UIControlStateNormal] sizeWithFont:button.titleLabel.font];
        CGFloat width = ceilf((CGFloat)textSize.width) + 24.0f;
        button.frame = CGRectMake(x, 8.0f, width, 30.0f);
        [button addTarget:self action:@selector(tabPressed:) forControlEvents:UIControlEventTouchUpInside];
        if (_canManage && tab >= 0)
        {
            UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(tabLongPressed:)];
            [button addGestureRecognizer:longPress];
        }
        x += width + 6.0f;
        [_tabsView addSubview:button];
        [tabButtons addObject:button];
    }
    _tabButtons = tabButtons;
    _tabsView.contentSize = CGSizeMake(x + 6.0f, 46.0f);
    [self layoutTabs];
}

- (void)loadCollections
{
    __weak TGStarGiftsGridController *weakSelf = self;
    [_collectionsDisposable setDisposable:[[[TGStarGiftsSignals giftCollectionsForPeerId:_peerId] deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *collections)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        strongSelf->_collections = collections != nil ? collections : @[];
        bool found = strongSelf->_collectionId == 0;
        for (TGStarGiftCollection *collection in strongSelf->_collections)
        {
            if (collection.collectionId == strongSelf->_collectionId)
            {
                found = true;
                break;
            }
        }
        if (!found)
            [strongSelf selectCollectionId:0];
        [strongSelf rebuildTabs];
    }]];
}

- (void)selectCollectionId:(int)collectionId
{
    [self selectCollectionId:collectionId force:false];
}

- (void)selectCollectionId:(int)collectionId force:(bool)force
{
    if (force || _collectionId != collectionId || _gifts.count == 0)
    {
        _collectionId = collectionId;
        [_loadDisposable setDisposable:nil];
        _loading = false;
        _reachedEnd = false;
        _nextOffset = nil;
        [_gifts removeAllObjects];
        _gridView.itemCount = 0;
        [_gridView reloadData];
        if (_gridView != nil)
        {
            UIEdgeInsets insets = _gridView.contentInset;
            [_gridView setContentOffset:CGPointMake(0.0f, -insets.top) animated:false];
        }
        [self rebuildTabs];
        if ([self isViewLoaded])
            [self loadMore];
    }
}

- (void)tabPressed:(id)sender
{
    int tag = (int)((UIView *)sender).tag;
    if (tag == -2)
    {
        [self createCollection];
        return;
    }
    int collectionId = 0;
    if (tag >= 0 && tag < (int)_collections.count)
        collectionId = [[_collections objectAtIndex:(NSUInteger)tag] collectionId];
    if (collectionId == _collectionId)
    {
        if (_canManage && tag >= 0 && tag < (int)_collections.count)
            [self presentActionsForCollection:[_collections objectAtIndex:(NSUInteger)tag]];
    }
    else
    {
        [self selectCollectionId:collectionId];
    }
}

- (void)tabLongPressed:(id)recognizer
{
    UILongPressGestureRecognizer *gesture = recognizer;
    if (gesture.state == UIGestureRecognizerStateBegan)
    {
        int tag = (int)gesture.view.tag;
        if (tag >= 0 && tag < (int)_collections.count)
            [self presentActionsForCollection:[_collections objectAtIndex:(NSUInteger)tag]];
    }
}

- (void)runCollectionAction:(SSignal *)action completion:(void (^)(id))completion
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] init];
    [progressWindow show:true];
    __weak TGStarGiftsGridController *weakSelf = self;
    [_actionDisposable setDisposable:[[action deliverOn:[SQueue mainQueue]] startWithNext:^(id next)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf != nil && completion != nil)
            completion(next);
    } error:^(__unused id error)
    {
        [progressWindow dismiss:true];
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"GiftCollections.Failed") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:^
    {
        [progressWindow dismiss:true];
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf loadCollections];
    }]];
}

- (void)createCollection
{
    TGStarGiftCollectionTitleController *controller = [[TGStarGiftCollectionTitleController alloc] initWithTitle:@"" isNew:true];
    __weak TGStarGiftsGridController *weakSelf = self;
    controller.completion = ^(NSString *title)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        [strongSelf.navigationController popToViewController:strongSelf animated:true];
        SSignal *signal = [TGStarGiftsSignals createGiftCollectionForPeerId:strongSelf->_peerId title:title gifts:@[]];
        [strongSelf runCollectionAction:signal completion:^(id next)
        {
            if ([next isKindOfClass:[TGStarGiftCollection class]])
            {
                TGStarGiftCollection *collection = next;
                strongSelf->_collections = [strongSelf->_collections arrayByAddingObject:collection];
                [strongSelf selectCollectionId:collection.collectionId];
            }
        }];
    };
    [self.navigationController pushViewController:controller animated:true];
}

- (void)pickGiftsForCollection:(TGStarGiftCollection *)collection removing:(bool)removing
{
    TGStarGiftsGridController *controller = [[TGStarGiftsGridController alloc] init];
    NSString *title = TGLocalized(removing ? @"GiftCollections.RemoveGifts" : @"GiftCollections.AddGifts");
    NSString *doneTitle = TGLocalized(removing ? @"GiftCollections.RemoveDone" : @"GiftCollections.AddDone");
    controller = [controller initForSelectionWithPeerId:_peerId collectionId:(removing ? collection.collectionId : 0) title:title doneTitle:doneTitle];
    __weak TGStarGiftsGridController *weakSelf = self;
    controller.selectionCompleted = ^(NSArray *gifts)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        [strongSelf.navigationController popToViewController:strongSelf animated:true];
        if (gifts.count != 0)
        {
            SSignal *signal = [TGStarGiftsSignals updateGiftCollection:collection.collectionId peerId:strongSelf->_peerId title:nil addGifts:(removing ? nil : gifts) removeGifts:(removing ? gifts : nil)];
            [strongSelf runCollectionAction:signal completion:^(__unused id next)
            {
                __strong TGStarGiftsGridController *controller = weakSelf;
                if (controller != nil)
                    [controller selectCollectionId:collection.collectionId force:true];
            }];
        }
    };
    [self.navigationController pushViewController:controller animated:true];
}

- (void)presentActionsForCollection:(TGStarGiftCollection *)collection
{
    NSUInteger index = [_collections indexOfObject:collection];
    if (index == NSNotFound)
        return;
    NSMutableArray *actions = [[NSMutableArray alloc] init];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"GiftCollections.AddGifts") action:@"add"]];
    if (collection.giftsCount >= 1)
        [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"GiftCollections.RemoveGifts") action:@"remove"]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"GiftCollections.Rename") action:@"rename"]];
    if (index > 0)
        [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"GiftCollections.MoveLeft") action:@"left"]];
    if (index + 1 < _collections.count)
        [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"GiftCollections.MoveRight") action:@"right"]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"GiftCollections.Delete") action:@"delete" type:TGActionSheetActionTypeDestructive]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"Common.Cancel") action:@"cancel" type:TGActionSheetActionTypeCancel]];

    __weak TGStarGiftsGridController *weakSelf = self;
    TGCustomActionSheet *sheet = [[TGCustomActionSheet alloc] initWithTitle:collection.title actions:actions actionBlock:^(__unused id target, NSString *action)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        if ([action isEqualToString:@"add"])
            [strongSelf pickGiftsForCollection:collection removing:false];
        else if ([action isEqualToString:@"remove"])
            [strongSelf pickGiftsForCollection:collection removing:true];
        else if ([action isEqualToString:@"rename"])
            [strongSelf renameCollection:collection];
        else if ([action isEqualToString:@"left"])
            [strongSelf moveCollection:collection by:-1];
        else if ([action isEqualToString:@"right"])
            [strongSelf moveCollection:collection by:1];
        else if ([action isEqualToString:@"delete"])
            [strongSelf deleteCollection:collection];
    } target:self];
    [sheet showInView:self.view];
}

- (void)renameCollection:(TGStarGiftCollection *)collection
{
    TGStarGiftCollectionTitleController *controller = [[TGStarGiftCollectionTitleController alloc] initWithTitle:collection.title isNew:false];
    __weak TGStarGiftsGridController *weakSelf = self;
    controller.completion = ^(NSString *title)
    {
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        [strongSelf.navigationController popToViewController:strongSelf animated:true];
        if (![title isEqualToString:collection.title])
        {
            SSignal *signal = [TGStarGiftsSignals updateGiftCollection:collection.collectionId peerId:strongSelf->_peerId title:title addGifts:nil removeGifts:nil];
            [strongSelf runCollectionAction:signal completion:nil];
        }
    };
    [self.navigationController pushViewController:controller animated:true];
}

- (void)moveCollection:(TGStarGiftCollection *)collection by:(int)offset
{
    NSMutableArray *collections = [_collections mutableCopy];
    NSUInteger index = [collections indexOfObject:collection];
    if (index == NSNotFound)
        return;
    NSInteger targetIndex = (NSInteger)index + offset;
    if (targetIndex < 0 || targetIndex >= (NSInteger)collections.count)
        return;
    [collections exchangeObjectAtIndex:index withObjectAtIndex:(NSUInteger)targetIndex];
    _collections = collections;
    [self rebuildTabs];
    NSMutableArray *order = [[NSMutableArray alloc] init];
    for (TGStarGiftCollection *item in collections)
        [order addObject:@(item.collectionId)];
    SSignal *signal = [TGStarGiftsSignals reorderGiftCollections:order peerId:_peerId];
    [self runCollectionAction:signal completion:nil];
}

- (void)deleteCollection:(TGStarGiftCollection *)collection
{
    int collectionId = collection.collectionId;
    __weak TGStarGiftsGridController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"GiftCollections.DeleteTitle") message:TGLocalized(@"GiftCollections.DeleteText") cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"GiftCollections.Delete") destructive:true completionBlock:^(bool okButtonPressed)
    {
        if (!okButtonPressed)
            return;
        __strong TGStarGiftsGridController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        SSignal *signal = [TGStarGiftsSignals deleteGiftCollection:collectionId peerId:strongSelf->_peerId];
        [strongSelf runCollectionAction:signal completion:^(__unused id next)
        {
            __strong TGStarGiftsGridController *controller = weakSelf;
            if (controller != nil && controller->_collectionId == collectionId)
                [controller selectCollectionId:0];
        }];
    } disableKeyboardWorkaround:false];
}

- (UIImage *)selectionImage:(bool)selected
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(26.0f, 26.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();

    UIColor *fillColor = selected ? TGAccentColor() : [UIColor colorWithWhite:0.0f alpha:0.4f];
    CGContextSetFillColorWithColor(context, fillColor.CGColor);
    CGRect rect = CGRectMake(1.5f, 1.5f, 23.0f, 23.0f);
    CGContextFillEllipseInRect(context, rect);

    CGContextSetStrokeColorWithColor(context, [UIColor whiteColor].CGColor);
    CGContextSetLineWidth(context, 1.5f);
    CGContextStrokeEllipseInRect(context, rect);

    if (selected)
    {
        CGContextSetLineWidth(context, 2.0f);
        CGContextSetLineCap(context, kCGLineCapRound);
        CGContextSetLineJoin(context, kCGLineJoinRound);
        CGContextMoveToPoint(context, 8.0f, 13.5f);
        CGContextAddLineToPoint(context, 11.5f, 17.0f);
        CGContextAddLineToPoint(context, 18.5f, 9.5f);
        CGContextStrokePath(context);
    }

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (void)updateSelectionIndicatorForTile:(UIView *)tile gift:(TGSavedStarGift *)gift
{
    UIImageView *indicator = (UIImageView *)[tile viewWithTag:20983];
    if (_selectionMode)
    {
        if (indicator == nil)
        {
            indicator = [[UIImageView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 26.0f, 26.0f)];
            indicator.tag = 20983;
            indicator.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleBottomMargin;
            [tile addSubview:indicator];
        }
        CGRect bounds = tile.bounds;
        indicator.frame = CGRectMake(bounds.size.width - 30.0f, 4.0f, 26.0f, 26.0f);
        indicator.hidden = false;
        bool selected = [_selectedGifts indexOfObjectIdenticalTo:gift] != NSNotFound;
        indicator.image = [self selectionImage:selected];
        [tile bringSubviewToFront:indicator];
    }
    else if (indicator != nil)
    {
        indicator.hidden = true;
    }
}

- (void)toggleSelectionAtIndex:(NSUInteger)index
{
    if (index < _gifts.count)
    {
        TGSavedStarGift *gift = [_gifts objectAtIndex:index];
        NSUInteger selectedIndex = [_selectedGifts indexOfObjectIdenticalTo:gift];
        if (selectedIndex == NSNotFound)
            [_selectedGifts addObject:gift];
        else
            [_selectedGifts removeObjectAtIndex:selectedIndex];
        _doneItem.enabled = _selectedGifts.count != 0;
        [_gridView reloadTileAtIndex:index];
    }
}

- (void)selectionDonePressed
{
    if (_selectedGifts.count != 0 && _selectionCompleted != nil)
        _selectionCompleted([_selectedGifts copy]);
}

@end
