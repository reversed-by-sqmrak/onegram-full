#import "TGInviteLinksController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressSpinnerView.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGButtonCollectionItem.h"
#import "TGChatInviteAdmin.h"
#import "TGChatInviteLink.h"
#import "TGChatInviteLinkList.h"
#import "TGChatInviteLinkSignals.h"
#import "TGChannelManagementSignals.h"
#import "TGCollectionItem.h"
#import "TGCollectionMenuSection.h"
#import "TGCollectionMenuSectionList.h"
#import "TGCollectionMenuView.h"
#import "TGCommentCollectionItem.h"
#import "TGConversation+Telegraph.h"
#import "TGCustomAlertView.h"
#import "TGDatabase.h"
#import "TGGroupInfoShareLinkLinkItem.h"
#import "TGGroupManagementSignals.h"
#import "TGHeaderCollectionItem.h"
#import "TGInterfaceManager.h"
#import "TGInviteLinkActions.h"
#import "TGInviteLinkCollectionItem.h"
#import "TGInviteLinkDetailsController.h"
#import "TGInviteLinkEditController.h"
#import "TGPresentation.h"
#import "TGPresentationPallete.h"
#import "TGTelegraph.h"
#import "TGUserSubtitleCollectionItem.h"
#import "TGVariantCollectionItem.h"

@interface TGInviteLinksController ()
{
    int64_t _peerId;
    int64_t _accessHash;
    int64_t _adminId;
    bool _isSelf;
    bool _isBroadcast;
    bool _canManageOtherAdmins;
    TGChatInviteLink *_primaryLink;
    NSArray *_activeLinks;
    int32_t _activeCount;
    NSArray *_revokedLinks;
    int32_t _revokedCount;
    NSArray *_admins;
    bool _loaded;
    SMetaDisposable *_loadDisposable;
    SMetaDisposable *_moreDisposable;
    SMetaDisposable *_actionDisposable;
    TGActivityIndicatorView *_activityIndicator;
    TGButtonCollectionItem *_shareItem;
}

- (void)_reload;
- (void)_applyActiveLinks:(NSArray *)links count:(int32_t)count append:(bool)append;
- (void)_generatePrimaryLink;
- (int32_t)_primaryOffset;
- (void)_rebuild;
- (void)copyPrimaryPressed;
- (void)sharePrimaryPressed;
- (void)primaryJoinedPressed;
- (void)revokePrimaryPressed;
- (void)_revokeLink:(TGChatInviteLink *)link;
- (void)createPressed;
- (void)_openLink:(TGChatInviteLink *)link;
- (void)_openAdminLinks:(int64_t)adminId;
- (void)loadMoreActivePressed;
- (void)loadMoreRevokedPressed;
- (void)deleteAllRevokedPressed;
- (void)_deleteAllRevoked;

@end

@implementation TGInviteLinksController

- (instancetype)initWithPeerId:(int64_t)peerId accessHash:(int64_t)accessHash adminId:(int64_t)adminId
{
    self = [super init];
    if (self != nil)
    {
        _peerId = peerId;
        _accessHash = accessHash;
        if (adminId == 0)
            adminId = TGTelegraphInstance.clientUserId;
        _adminId = adminId;
        _isSelf = adminId == TGTelegraphInstance.clientUserId;

        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
        _isBroadcast = TGPeerIdIsChannel(peerId) && !conversation.isChannelGroup;
        if (TGPeerIdIsChannel(peerId))
            _canManageOtherAdmins = conversation.channelRole == TGChannelRoleCreator;
        else
            _canManageOtherAdmins = conversation.isCreator;

        if (_isSelf)
        {
            [self setTitle:TGLocalized(@"InviteLink.Title")];
        }
        else
        {
            TGUser *user = [TGDatabaseInstance() loadUser:_adminId];
            NSString *displayName = user.displayName;
            [self setTitle:displayName.length != 0 ? displayName : TGLocalized(@"InviteLink.Title")];
        }

        _loadDisposable = [[SMetaDisposable alloc] init];
        _moreDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];

        [self _reload];
    }
    return self;
}

- (void)dealloc
{
    [_loadDisposable dispose];
    [_moreDisposable dispose];
    [_actionDisposable dispose];
}

- (void)loadView
{
    [super loadView];
    if (!_loaded)
    {
        _activityIndicator = [[TGActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
        _activityIndicator.color = [self presentation].pallete.collectionMenuSpinnerColor;
        _activityIndicator.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        CGRect bounds = [self view].frame;
        CGRect indicatorFrame = _activityIndicator.frame;
        _activityIndicator.frame = CGRectMake(floorf((bounds.size.width - indicatorFrame.size.width) * 0.5f), floorf((bounds.size.height - indicatorFrame.size.height) * 0.5f), indicatorFrame.size.width, indicatorFrame.size.height);
        [_activityIndicator startAnimating];
        [[self view] addSubview:_activityIndicator];
        [[self collectionView] setAlpha:0.0f];
    }
}

- (void)_reload
{
    SSignal *activeSignal = [TGChatInviteLinkSignals inviteLinksForPeerId:_peerId accessHash:_accessHash adminId:_adminId revoked:false offset:nil limit:50];
    SSignal *revokedSignal = [TGChatInviteLinkSignals inviteLinksForPeerId:_peerId accessHash:_accessHash adminId:_adminId revoked:true offset:nil limit:50];
    SSignal *adminsSignal = nil;
    if (_canManageOtherAdmins && _isBroadcast)
        adminsSignal = [[TGChatInviteLinkSignals invitingAdminsForPeerId:_peerId accessHash:_accessHash] catch:^SSignal *(__unused id error)
        {
            return [SSignal single:@[]];
        }];
    else
        adminsSignal = [SSignal single:@[]];

    __weak TGInviteLinksController *weakSelf = self;
    [_loadDisposable setDisposable:[[[SSignal combineSignals:@[activeSignal, revokedSignal, adminsSignal]] deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *values) {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;

        TGChatInviteLinkList *active = values[0];
        TGChatInviteLinkList *revoked = values[1];
        NSArray *admins = values[2];
        [strongSelf _applyActiveLinks:active.links count:active.count append:false];
        strongSelf->_revokedLinks = revoked.links;
        strongSelf->_revokedCount = revoked.count;

        NSMutableArray *filteredAdmins = [[NSMutableArray alloc] init];
        for (TGChatInviteAdmin *admin in admins)
        {
            if (admin.adminId != TGTelegraphInstance.clientUserId)
                [filteredAdmins addObject:admin];
        }
        strongSelf->_admins = filteredAdmins;
        strongSelf->_loaded = true;
        if (strongSelf->_primaryLink == nil && strongSelf->_isSelf)
            [strongSelf _generatePrimaryLink];
        [strongSelf _rebuild];
    } error:^(__unused id error) {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_loaded = true;
            [strongSelf _rebuild];
        }
    } completed:nil]];
}

- (void)_applyActiveLinks:(NSArray *)links count:(int32_t)count append:(bool)append
{
    NSMutableArray *activeLinks = append ? [[NSMutableArray alloc] initWithArray:_activeLinks] : [[NSMutableArray alloc] init];
    if (!append)
        _primaryLink = nil;

    for (TGChatInviteLink *link in links)
    {
        if (link.permanent && _primaryLink == nil)
            _primaryLink = link;
        else if (![activeLinks containsObject:link])
            [activeLinks addObject:link];
    }
    _activeLinks = activeLinks;
    _activeCount = count;
}

- (void)_generatePrimaryLink
{
    SSignal *signal = nil;
    if (TGPeerIdIsChannel(_peerId))
        signal = [TGChannelManagementSignals exportChannelInvitationLink:_peerId accessHash:_accessHash];
    else
        signal = [TGGroupManagementSignals exportGroupInvitationLink:-_peerId];

    __weak TGInviteLinksController *weakSelf = self;
    [_actionDisposable setDisposable:[[signal deliverOn:[SQueue mainQueue]] startWithNext:^(__unused id value)
    {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf _reload];
    }]];
}

- (int32_t)_primaryOffset
{
    return _primaryLink != nil ? 1 : 0;
}

- (void)_rebuild
{
    if (_loaded)
    {
        [_activityIndicator stopAnimating];
        [_activityIndicator removeFromSuperview];
        _activityIndicator = nil;
        [[self collectionView] setAlpha:1.0f];
    }

    while ([self menuSections].sections.count != 0)
        [[self menuSections] deleteSection:0];

    __weak TGInviteLinksController *weakSelf = self;
    void (^openLink)(TGChatInviteLink *) = ^(TGChatInviteLink *link)
    {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf _openLink:link];
    };

    if (_primaryLink != nil)
    {
        NSMutableArray *primaryItems = [[NSMutableArray alloc] init];
        [primaryItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.InviteLink")]];
        TGGroupInfoShareLinkLinkItem *linkField = [[TGGroupInfoShareLinkLinkItem alloc] init];
        linkField.text = _primaryLink.link;
        [primaryItems addObject:linkField];
        [primaryItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(_isSelf ? @"InviteLink.PrimaryLinkHelpChannel" : @"InviteLink.PrimaryLinkHelpGroup")]];
        TGCollectionMenuSection *primarySection = [[TGCollectionMenuSection alloc] initWithItems:primaryItems];
        primarySection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:primarySection];

        NSMutableArray *actionItems = [[NSMutableArray alloc] init];
        TGButtonCollectionItem *copyItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.CopyLink") action:@selector(copyPrimaryPressed)];
        copyItem.deselectAutomatically = true;
        [actionItems addObject:copyItem];

        _shareItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.ShareLink") action:@selector(sharePrimaryPressed)];
        _shareItem.deselectAutomatically = true;
        [actionItems addObject:_shareItem];

        TGVariantCollectionItem *joinedItem = [[TGVariantCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.Joined") variant:[NSString stringWithFormat:@"%d", _primaryLink.usage] action:@selector(primaryJoinedPressed)];
        joinedItem.deselectAutomatically = true;
        [actionItems addObject:joinedItem];

        if (_isSelf || _isBroadcast)
        {
            TGButtonCollectionItem *revokeItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.RevokeLink") action:@selector(revokePrimaryPressed)];
            revokeItem.titleColor = [self presentation].pallete.collectionMenuDestructiveColor;
            revokeItem.deselectAutomatically = true;
            [actionItems addObject:revokeItem];
        }

        TGCollectionMenuSection *actionSection = [[TGCollectionMenuSection alloc] initWithItems:actionItems];
        actionSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:actionSection];
    }

    if (_isSelf || _activeLinks.count != 0)
    {
        NSMutableArray *additionalItems = [[NSMutableArray alloc] init];
        [additionalItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.AdditionalLinks")]];
        if (_isSelf)
        {
            TGButtonCollectionItem *createItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.Create") action:@selector(createPressed)];
            createItem.titleColor = [self presentation].pallete.collectionMenuAccentColor;
            createItem.deselectAutomatically = true;
            [additionalItems addObject:createItem];
        }
        for (TGChatInviteLink *link in _activeLinks)
            [additionalItems addObject:[[TGInviteLinkCollectionItem alloc] initWithLink:link selected:openLink]];

        if ((int32_t)_activeLinks.count - [self _primaryOffset] < _activeCount)
        {
            TGButtonCollectionItem *moreItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.ShowMore") action:@selector(loadMoreActivePressed)];
            moreItem.titleColor = [self presentation].pallete.collectionMenuAccentColor;
            moreItem.deselectAutomatically = true;
            [additionalItems addObject:moreItem];
        }
        if (_isSelf)
            [additionalItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"InviteLink.CreateInfo")]];

        TGCollectionMenuSection *additionalSection = [[TGCollectionMenuSection alloc] initWithItems:additionalItems];
        additionalSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:additionalSection];
    }

    if (_admins.count != 0)
    {
        NSMutableArray *adminItems = [[NSMutableArray alloc] init];
        [adminItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.OtherAdminsLinks")]];
        for (TGChatInviteAdmin *admin in _admins)
        {
            TGUser *user = [TGDatabaseInstance() loadUser:admin.adminId];
            if (user != nil)
            {
                NSString *subtitle = [effectiveLocalization() getPluralized:@"InviteLink.AdminInvites" count:admin.invitesCount];
                TGUserSubtitleCollectionItem *item = [[TGUserSubtitleCollectionItem alloc] initWithUser:user subtitle:subtitle selected:^
                {
                    TGInviteLinksController *strongSelf = weakSelf;
                    if (strongSelf != nil)
                        [strongSelf _openAdminLinks:admin.adminId];
                }];
                item.showsDisclosure = true;
                [adminItems addObject:item];
            }
        }
        TGCollectionMenuSection *adminSection = [[TGCollectionMenuSection alloc] initWithItems:adminItems];
        adminSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:adminSection];
    }

    if (_revokedLinks.count != 0)
    {
        NSMutableArray *revokedItems = [[NSMutableArray alloc] init];
        [revokedItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.RevokedLinks")]];

        TGButtonCollectionItem *deleteAllItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.DeleteAllRevokedLinks") action:@selector(deleteAllRevokedPressed)];
        deleteAllItem.titleColor = [self presentation].pallete.collectionMenuDestructiveColor;
        deleteAllItem.deselectAutomatically = true;
        [revokedItems addObject:deleteAllItem];

        for (TGChatInviteLink *link in _revokedLinks)
            [revokedItems addObject:[[TGInviteLinkCollectionItem alloc] initWithLink:link selected:openLink]];

        if ((int32_t)_revokedLinks.count < _revokedCount)
        {
            TGButtonCollectionItem *moreItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.ShowMore") action:@selector(loadMoreRevokedPressed)];
            moreItem.titleColor = [self presentation].pallete.collectionMenuAccentColor;
            moreItem.deselectAutomatically = true;
            [revokedItems addObject:moreItem];
        }

        TGCollectionMenuSection *revokedSection = [[TGCollectionMenuSection alloc] initWithItems:revokedItems];
        revokedSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
        [[self menuSections] addSection:revokedSection];
    }

    [[self collectionView] reloadData];
}

- (void)copyPrimaryPressed
{
    [TGInviteLinkActions copyLink:_primaryLink.link];
}

- (void)sharePrimaryPressed
{
    [TGInviteLinkActions shareLink:_primaryLink.link fromController:self sourceView:[self view]];
}

- (void)primaryJoinedPressed
{
    if (_primaryLink != nil)
        [self _openLink:_primaryLink];
}

- (void)revokePrimaryPressed
{
    __weak TGInviteLinksController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"InviteLink.RevokePrimaryAlert") cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"InviteLink.RevokeAction") destructive:true completionBlock:^(bool okButtonPressed)
    {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
            [strongSelf _revokeLink:strongSelf->_primaryLink];
    } disableKeyboardWorkaround:false];
}

- (void)_revokeLink:(TGChatInviteLink *)link
{
    if (link == nil)
        return;

    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];
    __weak TGInviteLinksController *weakSelf = self;
    SSignal *signal = [TGChatInviteLinkSignals revokeInviteLinkForPeerId:_peerId accessHash:_accessHash link:link.link];
    [_actionDisposable setDisposable:[[[signal deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:^(__unused id value) {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf _reload];
    } error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

- (void)createPressed
{
    __weak TGInviteLinksController *weakSelf = self;
    TGInviteLinkEditController *controller = [[TGInviteLinkEditController alloc] initWithPeerId:_peerId accessHash:_accessHash link:nil completion:^(__unused TGChatInviteLink *link)
    {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf _reload];
    }];
    TGNavigationController *navigationController = [TGNavigationController navigationControllerWithControllers:@[controller]];
    [self presentViewController:navigationController animated:true completion:nil];
}

- (void)_openLink:(TGChatInviteLink *)link
{
    __weak TGInviteLinksController *weakSelf = self;
    TGInviteLinkDetailsController *controller = [[TGInviteLinkDetailsController alloc] initWithPeerId:_peerId accessHash:_accessHash link:link changed:^
    {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf _reload];
    }];
    [[self navigationController] pushViewController:controller animated:true];
}

- (void)_openAdminLinks:(int64_t)adminId
{
    TGInviteLinksController *controller = [[TGInviteLinksController alloc] initWithPeerId:_peerId accessHash:_accessHash adminId:adminId];
    [[self navigationController] pushViewController:controller animated:true];
}

- (void)loadMoreActivePressed
{
    TGChatInviteLink *offset = [_activeLinks lastObject];
    if (offset == nil)
        return;

    __weak TGInviteLinksController *weakSelf = self;
    [_moreDisposable setDisposable:[[[TGChatInviteLinkSignals inviteLinksForPeerId:_peerId accessHash:_accessHash adminId:_adminId revoked:false offset:offset limit:50] deliverOn:[SQueue mainQueue]] startWithNext:^(TGChatInviteLinkList *result)
    {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            [strongSelf _applyActiveLinks:result.links count:result.count append:true];
            [strongSelf _rebuild];
        }
    }]];
}

- (void)loadMoreRevokedPressed
{
    TGChatInviteLink *offset = [_revokedLinks lastObject];
    if (offset == nil)
        return;

    __weak TGInviteLinksController *weakSelf = self;
    [_moreDisposable setDisposable:[[[TGChatInviteLinkSignals inviteLinksForPeerId:_peerId accessHash:_accessHash adminId:_adminId revoked:true offset:offset limit:50] deliverOn:[SQueue mainQueue]] startWithNext:^(TGChatInviteLinkList *result)
    {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            NSMutableArray *links = [[NSMutableArray alloc] initWithArray:strongSelf->_revokedLinks];
            for (TGChatInviteLink *link in result.links)
            {
                if (![links containsObject:link])
                    [links addObject:link];
            }
            strongSelf->_revokedLinks = links;
            strongSelf->_revokedCount = result.count;
            [strongSelf _rebuild];
        }
    }]];
}

- (void)deleteAllRevokedPressed
{
    __weak TGInviteLinksController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"InviteLink.DeleteAllRevokedLinksAlert") cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"InviteLink.DeleteAction") destructive:true completionBlock:^(bool okButtonPressed)
    {
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
            [strongSelf _deleteAllRevoked];
    } disableKeyboardWorkaround:false];
}

- (void)_deleteAllRevoked
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];
    __weak TGInviteLinksController *weakSelf = self;
    SSignal *signal = [TGChatInviteLinkSignals deleteRevokedInviteLinksForPeerId:_peerId accessHash:_accessHash adminId:_adminId];
    [_actionDisposable setDisposable:[[[signal deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:nil error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:^{
        TGInviteLinksController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_revokedLinks = @[];
            strongSelf->_revokedCount = 0;
            [strongSelf _rebuild];
        }
    }]];
}

@end
