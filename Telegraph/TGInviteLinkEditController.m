#import "TGInviteLinkEditController.h"

#import "../OnegramRuntime/OGRemoteClock.h"
#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDateUtils.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGButtonCollectionItem.h"
#import "TGChatInviteLink.h"
#import "TGChatInviteLinkRevocation.h"
#import "TGChatInviteLinkSignals.h"
#import "TGCheckCollectionItem.h"
#import "TGCollectionMenuSection.h"
#import "TGCollectionMenuSectionList.h"
#import "TGCollectionMenuView.h"
#import "TGCommentCollectionItem.h"
#import "TGConversation+Telegraph.h"
#import "TGCustomAlertView.h"
#import "TGDatabase.h"
#import "TGHeaderCollectionItem.h"
#import "TGPickerSheet.h"
#import "TGPresentation.h"
#import "TGPresentationPallete.h"
#import "TGSwitchCollectionItem.h"
#import "TGUsernameCollectionItem.h"
#import "TGVariantCollectionItem.h"

static NSArray *TGInviteLinkUsageValues(void)
{
    return @[@1, @10, @50, @100, @0];
}

@interface TGInviteLinkEditController ()
{
    int64_t _peerId;
    int64_t _accessHash;
    TGChatInviteLink *_link;
    void (^_completion)(TGChatInviteLink *link);
    bool _isBroadcast;
    int32_t _expireMode;
    int32_t _customExpireDate;
    int32_t _usageLimit;
    bool _requestNeeded;
    NSString *_title;
    TGUsernameCollectionItem *_titleItem;
    TGSwitchCollectionItem *_requestItem;
    TGCommentCollectionItem *_requestCommentItem;
    NSArray *_expireItems;
    TGVariantCollectionItem *_customExpireItem;
    NSArray *_usageItems;
    TGUsernameCollectionItem *_customUsageItem;
    TGPickerSheet *_pickerSheet;
    SMetaDisposable *_disposable;
}

- (void)_updateChecks;
- (void)_rebuild;
- (void)expireItemPressed:(TGCheckCollectionItem *)item;
- (void)customExpirePressed;
- (void)usageItemPressed:(TGCheckCollectionItem *)item;
- (int32_t)_expireDate;
- (void)cancelPressed;
- (void)savePressed;
- (void)revokePressed;
- (void)_revoke;

@end

@implementation TGInviteLinkEditController

- (instancetype)initWithPeerId:(int64_t)peerId accessHash:(int64_t)accessHash link:(TGChatInviteLink *)link completion:(void (^)(TGChatInviteLink *link))completion
{
    self = [super init];
    if (self != nil)
    {
        _peerId = peerId;
        _accessHash = accessHash;
        _link = link;
        _completion = [completion copy];
        _disposable = [[SMetaDisposable alloc] init];

        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
        _isBroadcast = TGPeerIdIsChannel(peerId) && !conversation.isChannelGroup;

        _title = link.title;
        _requestNeeded = link.requestNeeded;
        _usageLimit = link.usageLimit;
        if (link != nil && link.expireDate != 0)
        {
            _expireMode = 4;
            _customExpireDate = link.expireDate;
        }
        else
        {
            _expireMode = 3;
        }

        [self setTitle:TGLocalized(link == nil ? @"InviteLink.Edit.CreateTitle" : @"InviteLink.Edit.EditTitle")];
        [self setLeftBarButtonItem:[[UIBarButtonItem alloc] initWithTitle:TGLocalized(@"Common.Cancel") style:UIBarButtonItemStylePlain target:self action:@selector(cancelPressed)]];
        [self setRightBarButtonItem:[[UIBarButtonItem alloc] initWithTitle:TGLocalized(link == nil ? @"InviteLink.Edit.Create" : @"InviteLink.Edit.Save") style:UIBarButtonItemStyleDone target:self action:@selector(savePressed)]];

        __weak TGInviteLinkEditController *weakSelf = self;

        _titleItem = [[TGUsernameCollectionItem alloc] init];
        _titleItem.placeholder = TGLocalized(@"InviteLink.Edit.NamePlaceholder");
        _titleItem.username = _title;
        _titleItem.usernameValid = true;
        _titleItem.clearable = true;
        _titleItem.autocapitalizationType = UITextAutocapitalizationTypeSentences;
        _titleItem.shouldChangeText = ^bool(NSString *text)
        {
            return text.length < 33;
        };
        _titleItem.usernameChanged = ^(NSString *value)
        {
            TGInviteLinkEditController *strongSelf = weakSelf;
            if (strongSelf != nil)
                strongSelf->_title = value;
        };

        _requestItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.Edit.RequestApproval") isOn:_requestNeeded];
        _requestItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGInviteLinkEditController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_requestNeeded = value;
                [strongSelf _rebuild];
            }
        };
        _requestCommentItem = [[TGCommentCollectionItem alloc] initWithFormattedText:@""];

        NSMutableArray *expireItems = [[NSMutableArray alloc] init];
        for (NSString *title in @[TGLocalized(@"InviteLink.Edit.ExpireHour"), TGLocalized(@"InviteLink.Edit.ExpireDay"), TGLocalized(@"InviteLink.Edit.ExpireWeek"), TGLocalized(@"InviteLink.Edit.NoLimit")])
            [expireItems addObject:[[TGCheckCollectionItem alloc] initWithTitle:title action:@selector(expireItemPressed:)]];
        _expireItems = expireItems;

        _customExpireItem = [[TGVariantCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.Edit.Custom") action:@selector(customExpirePressed)];
        _customExpireItem.deselectAutomatically = true;

        NSMutableArray *usageItems = [[NSMutableArray alloc] init];
        for (NSNumber *value in TGInviteLinkUsageValues())
        {
            NSString *title = value.intValue != 0 ? [NSString stringWithFormat:@"%d", value.intValue] : TGLocalized(@"InviteLink.Edit.NoLimit");
            [usageItems addObject:[[TGCheckCollectionItem alloc] initWithTitle:title action:@selector(usageItemPressed:)]];
        }
        _usageItems = usageItems;

        _customUsageItem = [[TGUsernameCollectionItem alloc] init];
        _customUsageItem.placeholder = TGLocalized(@"InviteLink.Edit.CustomUsagePlaceholder");
        _customUsageItem.keyboardType = UIKeyboardTypeNumberPad;
        _customUsageItem.usernameValid = true;
        _customUsageItem.clearable = true;
        if (_usageLimit != 0 && ![TGInviteLinkUsageValues() containsObject:@(_usageLimit)])
            _customUsageItem.username = [NSString stringWithFormat:@"%d", _usageLimit];
        _customUsageItem.shouldChangeText = ^bool(NSString *text)
        {
            if (text.length > 6)
                return false;
            NSRange range = [text rangeOfCharacterFromSet:[[NSCharacterSet decimalDigitCharacterSet] invertedSet]];
            return range.location == NSNotFound;
        };
        _customUsageItem.usernameChanged = ^(NSString *value)
        {
            TGInviteLinkEditController *strongSelf = weakSelf;
            if (strongSelf != nil && value.length != 0)
            {
                strongSelf->_usageLimit = value.intValue;
                [strongSelf _updateChecks];
            }
        };

        [self _rebuild];
    }
    return self;
}

- (void)dealloc
{
    [_disposable dispose];
}

- (void)_updateChecks
{
    for (NSUInteger i = 0; i < _expireItems.count; i++)
    {
        TGCheckCollectionItem *item = _expireItems[i];
        item.isChecked = (int32_t)i == _expireMode;
    }

    if (_expireMode == 4 && _customExpireDate != 0)
        _customExpireItem.variant = [TGDateUtils stringForPreciseDate:_customExpireDate];
    else
        _customExpireItem.variant = @"";

    NSArray *usageValues = TGInviteLinkUsageValues();
    bool hasCustomUsage = _customUsageItem.username.length != 0;
    for (NSUInteger i = 0; i < _usageItems.count; i++)
    {
        TGCheckCollectionItem *item = _usageItems[i];
        item.isChecked = !hasCustomUsage && [usageValues[i] intValue] == _usageLimit;
    }

    NSString *comment = nil;
    if (_requestNeeded)
        comment = _isBroadcast ? @"InviteLink.Edit.RequestApprovalOnChannel" : @"InviteLink.Edit.RequestApprovalOnGroup";
    else
        comment = _isBroadcast ? @"InviteLink.Edit.RequestApprovalOffChannel" : @"InviteLink.Edit.RequestApprovalOffGroup";
    [_requestCommentItem setFormattedText:TGLocalized(comment)];
}

- (void)_rebuild
{
    while ([self menuSections].sections.count != 0)
        [[self menuSections] deleteSection:0];

    TGCollectionMenuSection *nameSection = [[TGCollectionMenuSection alloc] initWithItems:@[[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.Edit.NameHeader")], _titleItem, [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"InviteLink.Edit.NameInfo")]]];
    nameSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
    [[self menuSections] addSection:nameSection];

    TGCollectionMenuSection *requestSection = [[TGCollectionMenuSection alloc] initWithItems:@[_requestItem, _requestCommentItem]];
    requestSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
    [[self menuSections] addSection:requestSection];

    NSMutableArray *durationItems = [[NSMutableArray alloc] init];
    [durationItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.Edit.LimitDuration")]];
    [durationItems addObjectsFromArray:_expireItems];
    [durationItems addObject:_customExpireItem];
    [durationItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"InviteLink.Edit.LimitDurationInfo")]];
    TGCollectionMenuSection *durationSection = [[TGCollectionMenuSection alloc] initWithItems:durationItems];
    durationSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
    [[self menuSections] addSection:durationSection];

    if (!_requestNeeded)
    {
        NSMutableArray *usageSectionItems = [[NSMutableArray alloc] init];
        [usageSectionItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.Edit.LimitUsage")]];
        [usageSectionItems addObjectsFromArray:_usageItems];
        [usageSectionItems addObject:_customUsageItem];
        [usageSectionItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"InviteLink.Edit.LimitUsageInfo")]];
        TGCollectionMenuSection *usageSection = [[TGCollectionMenuSection alloc] initWithItems:usageSectionItems];
        usageSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:usageSection];
    }

    if (_link != nil && !_link.revoked)
    {
        TGButtonCollectionItem *revokeItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.RevokeLink") action:@selector(revokePressed)];
        revokeItem.titleColor = [self presentation].pallete.collectionMenuDestructiveColor;
        revokeItem.deselectAutomatically = true;
        TGCollectionMenuSection *revokeSection = [[TGCollectionMenuSection alloc] initWithItems:@[revokeItem]];
        revokeSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 32.0f, 0.0f);
        [[self menuSections] addSection:revokeSection];
    }

    [self _updateChecks];
    [[self collectionView] reloadData];
}

- (void)expireItemPressed:(TGCheckCollectionItem *)item
{
    NSUInteger index = [_expireItems indexOfObject:item];
    if (index == NSNotFound)
        return;
    _expireMode = (int32_t)index;
    [self _updateChecks];
}

- (void)customExpirePressed
{
    [[self view] endEditing:true];
    __weak TGInviteLinkEditController *weakSelf = self;
    _pickerSheet = [[TGPickerSheet alloc] initWithDateSelection:^(NSTimeInterval item)
    {
        TGInviteLinkEditController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            if ((int32_t)item <= (int32_t)OGRemoteClockTime())
            {
                strongSelf->_expireMode = 3;
            }
            else
            {
                strongSelf->_expireMode = 4;
                strongSelf->_customExpireDate = (int32_t)item;
            }
            [strongSelf _updateChecks];
        }
    } banTimeout:true];
    _pickerSheet.emptyValue = TGLocalized(@"InviteLink.Edit.NoLimit");
    [_pickerSheet show];
}

- (void)usageItemPressed:(TGCheckCollectionItem *)item
{
    NSUInteger index = [_usageItems indexOfObject:item];
    if (index == NSNotFound)
        return;
    _usageLimit = [TGInviteLinkUsageValues()[index] intValue];
    _customUsageItem.username = @"";
    [_customUsageItem resignFirstResponder];
    [self _updateChecks];
}

- (int32_t)_expireDate
{
    int32_t now = (int32_t)OGRemoteClockTime();
    switch (_expireMode)
    {
        case 0:
            return now + 3600;
        case 1:
            return now + 86400;
        case 2:
            return now + 604800;
        case 4:
            return _customExpireDate;
        default:
            return 0;
    }
}

- (void)cancelPressed
{
    [[self presentingViewController] dismissViewControllerAnimated:true completion:nil];
}

- (void)savePressed
{
    [[self view] endEditing:true];
    NSString *title = [_titleItem.username stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    int32_t usageLimit = _requestNeeded ? 0 : _usageLimit;
    SSignal *signal = nil;
    if (_link != nil)
        signal = [TGChatInviteLinkSignals editInviteLinkForPeerId:_peerId accessHash:_accessHash link:_link.link title:title expireDate:[self _expireDate] usageLimit:usageLimit requestNeeded:_requestNeeded];
    else
        signal = [TGChatInviteLinkSignals createInviteLinkForPeerId:_peerId accessHash:_accessHash title:title expireDate:[self _expireDate] usageLimit:usageLimit requestNeeded:_requestNeeded];

    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];
    __weak TGInviteLinkEditController *weakSelf = self;
    [_disposable setDisposable:[[[signal deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:^(TGChatInviteLink *link) {
        TGInviteLinkEditController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            if (strongSelf->_completion != nil)
                strongSelf->_completion(link);
            [[strongSelf presentingViewController] dismissViewControllerAnimated:true completion:nil];
        }
    } error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

- (void)revokePressed
{
    __weak TGInviteLinkEditController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"InviteLink.RevokeAlert") cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"InviteLink.RevokeAction") destructive:true completionBlock:^(bool okButtonPressed)
    {
        TGInviteLinkEditController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
            [strongSelf _revoke];
    } disableKeyboardWorkaround:false];
}

- (void)_revoke
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];
    __weak TGInviteLinkEditController *weakSelf = self;
    SSignal *signal = [TGChatInviteLinkSignals revokeInviteLinkForPeerId:_peerId accessHash:_accessHash link:_link.link];
    [_disposable setDisposable:[[[signal deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:^(TGChatInviteLinkRevocation *revocation) {
        TGInviteLinkEditController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            if (strongSelf->_completion != nil)
                strongSelf->_completion(revocation.revokedLink);
            [[strongSelf presentingViewController] dismissViewControllerAnimated:true completion:nil];
        }
    } error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

@end
