#import "TGInviteLinkDetailsController.h"

#import "../OnegramRuntime/OGRemoteClock.h"
#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDateUtils.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGActionSheet.h"
#import "TGButtonCollectionItem.h"
#import "TGChatInviteImporter.h"
#import "TGChatInviteImporterList.h"
#import "TGChatInviteLink.h"
#import "TGChatInviteLinkRevocation.h"
#import "TGChatInviteLinkSignals.h"
#import "TGCollectionMenuSection.h"
#import "TGCollectionMenuSectionList.h"
#import "TGCollectionMenuView.h"
#import "TGCommentCollectionItem.h"
#import "TGConversation+Telegraph.h"
#import "TGCustomActionSheet.h"
#import "TGCustomAlertView.h"
#import "TGDatabase.h"
#import "TGGroupInfoShareLinkLinkItem.h"
#import "TGHeaderCollectionItem.h"
#import "TGInterfaceManager.h"
#import "TGInviteLinkActions.h"
#import "TGInviteLinkCollectionItem.h"
#import "TGInviteLinkEditController.h"
#import "TGPresentation.h"
#import "TGPresentationPallete.h"
#import "TGTelegraph.h"
#import "TGUserSubtitleCollectionItem.h"
#import "TGVariantCollectionItem.h"

@interface TGInviteLinkDetailsController ()
{
    int64_t _peerId;
    int64_t _accessHash;
    TGChatInviteLink *_link;
    void (^_changed)(void);
    bool _isBroadcast;
    NSArray *_importers;
    int32_t _importersCount;
    NSArray *_requesters;
    int32_t _requestersCount;
    TGButtonCollectionItem *_shareItem;
    SMetaDisposable *_loadDisposable;
    SMetaDisposable *_moreDisposable;
    SMetaDisposable *_actionDisposable;
}

- (void)_updateTitle;
- (void)_notifyChanged;
- (void)_reload;
- (void)_rebuild;
- (void)copyPressed;
- (void)sharePressed;
- (void)editPressed;
- (void)loadMorePressed;
- (void)_requesterSelected:(int64_t)userId;
- (void)_processRequest:(int64_t)userId approve:(bool)approve;
- (void)approveAllPressed;
- (void)dismissAllPressed;
- (void)_processAll:(bool)approve;
- (void)revokePressed;
- (void)_revoke;
- (void)deletePressed;
- (void)_delete;

@end

@implementation TGInviteLinkDetailsController

- (instancetype)initWithPeerId:(int64_t)peerId accessHash:(int64_t)accessHash link:(TGChatInviteLink *)link changed:(void (^)(void))changed
{
    self = [super init];
    if (self != nil)
    {
        _peerId = peerId;
        _accessHash = accessHash;
        _link = link;
        _changed = [changed copy];

        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
        _isBroadcast = TGPeerIdIsChannel(peerId) && !conversation.isChannelGroup;

        _loadDisposable = [[SMetaDisposable alloc] init];
        _moreDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];

        [self _updateTitle];
        [self _rebuild];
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

- (void)_updateTitle
{
    NSString *title = _link.title;
    if (title.length == 0)
        title = TGLocalized(@"InviteLink.InviteLinkTitle");
    [self setTitle:title];

    if (_link.permanent || _link.revoked)
        [self setRightBarButtonItem:nil];
    else
        [self setRightBarButtonItem:[[UIBarButtonItem alloc] initWithTitle:TGLocalized(@"Common.Edit") style:UIBarButtonItemStylePlain target:self action:@selector(editPressed)]];
}

- (void)_notifyChanged
{
    if (_changed != nil)
        _changed();
}

- (void)_reload
{
    __weak TGInviteLinkDetailsController *weakSelf = self;
    SSignal *linkSignal = [[TGChatInviteLinkSignals inviteLinkForPeerId:_peerId accessHash:_accessHash link:_link.link] catch:^SSignal *(__unused id error)
    {
        return [SSignal single:[NSNull null]];
    }];
    SSignal *importersSignal = [TGChatInviteLinkSignals importersForPeerId:_peerId accessHash:_accessHash link:_link.link requested:false query:nil offset:nil limit:50];
    SSignal *requestersSignal = nil;
    if (_link.requestNeeded && !_link.revoked)
        requestersSignal = [TGChatInviteLinkSignals importersForPeerId:_peerId accessHash:_accessHash link:_link.link requested:true query:nil offset:nil limit:50];
    else
        requestersSignal = [SSignal single:[NSNull null]];

    [_loadDisposable setDisposable:[[[SSignal combineSignals:@[linkSignal, importersSignal, requestersSignal]] deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *values)
    {
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;

        if ([values[0] isKindOfClass:[TGChatInviteLink class]])
        {
            strongSelf->_link = values[0];
            [strongSelf _updateTitle];
        }
        TGChatInviteImporterList *importers = values[1];
        strongSelf->_importers = importers.importers;
        strongSelf->_importersCount = importers.count;
        if ([values[2] isKindOfClass:[TGChatInviteImporterList class]])
        {
            TGChatInviteImporterList *requesters = values[2];
            strongSelf->_requesters = requesters.importers;
            strongSelf->_requestersCount = requesters.count;
        }
        else
        {
            strongSelf->_requesters = nil;
            strongSelf->_requestersCount = 0;
        }
        [strongSelf _rebuild];
    }]];
}

- (void)_rebuild
{
    while ([self menuSections].sections.count != 0)
        [[self menuSections] deleteSection:0];

    int32_t time = (int32_t)OGRemoteClockTime();
    bool isActive = [_link isActiveAtTime:time];

    NSMutableArray *linkItems = [[NSMutableArray alloc] init];
    [linkItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.InviteLink")]];
    TGGroupInfoShareLinkLinkItem *linkField = [[TGGroupInfoShareLinkLinkItem alloc] init];
    linkField.text = _link.link;
    [linkItems addObject:linkField];
    [linkItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:[TGInviteLinkCollectionItem statusForLink:_link time:time]]];
    TGCollectionMenuSection *linkSection = [[TGCollectionMenuSection alloc] initWithItems:linkItems];
    linkSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
    [[self menuSections] addSection:linkSection];

    if (isActive)
    {
        TGButtonCollectionItem *copyItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.CopyLink") action:@selector(copyPressed)];
        copyItem.deselectAutomatically = true;
        _shareItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.ShareLink") action:@selector(sharePressed)];
        _shareItem.deselectAutomatically = true;
        TGCollectionMenuSection *actionsSection = [[TGCollectionMenuSection alloc] initWithItems:@[copyItem, _shareItem]];
        actionsSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:actionsSection];
    }

    NSMutableArray *infoItems = [[NSMutableArray alloc] init];
    if (_link.adminId != 0 && _link.adminId != TGTelegraphInstance.clientUserId)
    {
        TGUser *creator = [TGDatabaseInstance() loadUser:_link.adminId];
        if (creator != nil)
        {
            [infoItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.CreatedBy")]];
            __weak TGInviteLinkDetailsController *weakSelf = self;
            TGUserSubtitleCollectionItem *creatorItem = [[TGUserSubtitleCollectionItem alloc] initWithUser:creator subtitle:[TGDateUtils stringForPreciseDate:_link.date] selected:^
            {
                TGInviteLinkDetailsController *strongSelf = weakSelf;
                if (strongSelf != nil)
                    [[TGInterfaceManager instance] navigateToProfileOfUser:_link.adminId];
            }];
            [infoItems addObject:creatorItem];
        }
    }
    if (_link.expireDate != 0)
    {
        NSString *title = [_link isExpiredAtTime:time] ? @"InviteLink.ExpiredAt" : @"InviteLink.ExpiresAt";
        TGVariantCollectionItem *item = [[TGVariantCollectionItem alloc] initWithTitle:TGLocalized(title) variant:[TGDateUtils stringForPreciseDate:_link.expireDate] action:NULL];
        item.selectable = false;
        item.hideArrow = true;
        [infoItems addObject:item];
    }
    if (_link.usageLimit != 0)
    {
        TGVariantCollectionItem *item = [[TGVariantCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.UsageLimit") variant:[NSString stringWithFormat:@"%d / %d", _link.usage, _link.usageLimit] action:NULL];
        item.selectable = false;
        item.hideArrow = true;
        [infoItems addObject:item];
    }
    if (infoItems.count != 0)
    {
        TGCollectionMenuSection *infoSection = [[TGCollectionMenuSection alloc] initWithItems:infoItems];
        infoSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:infoSection];
    }

    if (_requesters.count != 0)
    {
        __weak TGInviteLinkDetailsController *weakSelf = self;
        NSMutableArray *requestItems = [[NSMutableArray alloc] init];
        [requestItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:[effectiveLocalization() getPluralized:@"InviteLink.RequestedHeader" count:(int32_t)_requesters.count]]];
        for (TGChatInviteImporter *requester in _requesters)
        {
            TGUser *user = [TGDatabaseInstance() loadUser:requester.userId];
            if (user != nil)
            {
                NSString *subtitle = [NSString stringWithFormat:TGLocalized(@"InviteLink.RequestedAt"), [TGDateUtils stringForMessageListDate:requester.date]];
                TGUserSubtitleCollectionItem *item = [[TGUserSubtitleCollectionItem alloc] initWithUser:user subtitle:subtitle selected:^
                {
                    TGInviteLinkDetailsController *strongSelf = weakSelf;
                    if (strongSelf != nil)
                        [strongSelf _requesterSelected:requester.userId];
                }];
                item.comment = requester.about;
                [requestItems addObject:item];
            }
        }
        if (_requesters.count >= 2)
        {
            TGButtonCollectionItem *approveItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(_isBroadcast ? @"JoinRequests.ApproveAllChannel" : @"JoinRequests.ApproveAllGroup") action:@selector(approveAllPressed)];
            approveItem.titleColor = [self presentation].pallete.collectionMenuAccentColor;
            approveItem.deselectAutomatically = true;
            [requestItems addObject:approveItem];

            TGButtonCollectionItem *dismissItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"JoinRequests.DismissAll") action:@selector(dismissAllPressed)];
            dismissItem.titleColor = [self presentation].pallete.collectionMenuDestructiveColor;
            dismissItem.deselectAutomatically = true;
            [requestItems addObject:dismissItem];
        }
        TGCollectionMenuSection *requestSection = [[TGCollectionMenuSection alloc] initWithItems:requestItems];
        requestSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:requestSection];
    }

    NSMutableArray *joinedItems = [[NSMutableArray alloc] init];
    NSString *joinedHeader = _importers.count != 0 ? [effectiveLocalization() getPluralized:@"InviteLink.JoinedHeader" count:(int32_t)_importers.count] : TGLocalized(@"InviteLink.JoinedHeaderNone");
    [joinedItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:joinedHeader]];
    for (TGChatInviteImporter *importer in _importers)
    {
        TGUser *user = [TGDatabaseInstance() loadUser:importer.userId];
        if (user != nil)
        {
            NSString *subtitle = [NSString stringWithFormat:TGLocalized(@"InviteLink.JoinedAt"), [TGDateUtils stringForMessageListDate:importer.date]];
            TGUserSubtitleCollectionItem *item = [[TGUserSubtitleCollectionItem alloc] initWithUser:user subtitle:subtitle selected:^
            {
                [[TGInterfaceManager instance] navigateToProfileOfUser:importer.userId];
            }];
            [joinedItems addObject:item];
        }
    }
    if ((int32_t)_importers.count < _importersCount)
    {
        TGButtonCollectionItem *moreItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.ShowMore") action:@selector(loadMorePressed)];
        moreItem.titleColor = [self presentation].pallete.collectionMenuAccentColor;
        moreItem.deselectAutomatically = true;
        [joinedItems addObject:moreItem];
    }
    if (_importers.count == 0)
        [joinedItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(_isBroadcast ? @"InviteLink.NoOneJoinedChannel" : @"InviteLink.NoOneJoinedGroup")]];
    TGCollectionMenuSection *joinedSection = [[TGCollectionMenuSection alloc] initWithItems:joinedItems];
    joinedSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
    [[self menuSections] addSection:joinedSection];

    TGButtonCollectionItem *destructiveItem = nil;
    if (_link.revoked)
        destructiveItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.DeleteLink") action:@selector(deletePressed)];
    else
        destructiveItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.RevokeLink") action:@selector(revokePressed)];
    destructiveItem.titleColor = [self presentation].pallete.collectionMenuDestructiveColor;
    destructiveItem.deselectAutomatically = true;
    TGCollectionMenuSection *destructiveSection = [[TGCollectionMenuSection alloc] initWithItems:@[destructiveItem]];
    destructiveSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
    [[self menuSections] addSection:destructiveSection];

    [[self collectionView] reloadData];
}

- (void)copyPressed
{
    [TGInviteLinkActions copyLink:_link.link];
}

- (void)sharePressed
{
    [TGInviteLinkActions shareLink:_link.link fromController:self sourceView:[self view]];
}

- (void)editPressed
{
    __weak TGInviteLinkDetailsController *weakSelf = self;
    TGInviteLinkEditController *controller = [[TGInviteLinkEditController alloc] initWithPeerId:_peerId accessHash:_accessHash link:_link completion:^(TGChatInviteLink *link)
    {
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf != nil && link != nil)
        {
            strongSelf->_link = link;
            [strongSelf _updateTitle];
            [strongSelf _notifyChanged];
            [strongSelf _reload];
        }
    }];
    TGNavigationController *navigationController = [TGNavigationController navigationControllerWithControllers:@[controller]];
    [self presentViewController:navigationController animated:true completion:nil];
}

- (void)loadMorePressed
{
    TGChatInviteImporter *lastImporter = [_importers lastObject];
    if (lastImporter == nil)
        return;

    __weak TGInviteLinkDetailsController *weakSelf = self;
    [_moreDisposable setDisposable:[[[TGChatInviteLinkSignals importersForPeerId:_peerId accessHash:_accessHash link:_link.link requested:false query:nil offset:lastImporter limit:50] deliverOn:[SQueue mainQueue]] startWithNext:^(TGChatInviteImporterList *result)
    {
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            NSMutableArray *importers = [[NSMutableArray alloc] initWithArray:strongSelf->_importers];
            [importers addObjectsFromArray:result.importers];
            strongSelf->_importers = importers;
            strongSelf->_importersCount = result.count;
            [strongSelf _rebuild];
        }
    }]];
}

- (void)_requesterSelected:(int64_t)userId
{
    __weak TGInviteLinkDetailsController *weakSelf = self;
    NSArray *actions = @[
        [[TGActionSheetAction alloc] initWithTitle:TGLocalized(_isBroadcast ? @"JoinRequests.ApproveChannel" : @"JoinRequests.ApproveGroup") action:@"approve"],
        [[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"JoinRequests.Dismiss") action:@"dismiss" type:TGActionSheetActionTypeDestructive],
        [[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"JoinRequests.OpenProfile") action:@"profile"],
        [[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"Common.Cancel") action:@"cancel" type:TGActionSheetActionTypeCancel]
    ];
    TGCustomActionSheet *sheet = [[TGCustomActionSheet alloc] initWithTitle:nil actions:actions actionBlock:^(__unused id target, NSString *action)
    {
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        if ([action isEqualToString:@"approve"])
            [strongSelf _processRequest:userId approve:true];
        else if ([action isEqualToString:@"dismiss"])
            [strongSelf _processRequest:userId approve:false];
        else if ([action isEqualToString:@"profile"])
            [[TGInterfaceManager instance] navigateToProfileOfUser:userId];
    } target:self];
    [sheet showInView:[self view]];
}

- (void)_processRequest:(int64_t)userId approve:(bool)approve
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];
    __weak TGInviteLinkDetailsController *weakSelf = self;
    SSignal *signal = [TGChatInviteLinkSignals processJoinRequestForPeerId:_peerId accessHash:_accessHash userId:userId approve:approve];
    [_actionDisposable setDisposable:[[[signal deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:nil error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:^{
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            [strongSelf _notifyChanged];
            [strongSelf _reload];
        }
    }]];
}

- (void)approveAllPressed
{
    [self _processAll:true];
}

- (void)dismissAllPressed
{
    [self _processAll:false];
}

- (void)_processAll:(bool)approve
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];
    __weak TGInviteLinkDetailsController *weakSelf = self;
    SSignal *signal = [TGChatInviteLinkSignals processAllJoinRequestsForPeerId:_peerId accessHash:_accessHash link:_link.link approve:approve];
    [_actionDisposable setDisposable:[[[signal deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:nil error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:^{
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            [strongSelf _notifyChanged];
            [strongSelf _reload];
        }
    }]];
}

- (void)revokePressed
{
    NSString *message = TGLocalized(_link.permanent ? @"InviteLink.RevokePrimaryAlert" : @"InviteLink.RevokeAlert");
    __weak TGInviteLinkDetailsController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:message cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"InviteLink.RevokeAction") destructive:true completionBlock:^(bool okButtonPressed)
    {
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
            [strongSelf _revoke];
    } disableKeyboardWorkaround:false];
}

- (void)_revoke
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];
    __weak TGInviteLinkDetailsController *weakSelf = self;
    [_actionDisposable setDisposable:[[[[TGChatInviteLinkSignals revokeInviteLinkForPeerId:_peerId accessHash:_accessHash link:_link.link] deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:^(TGChatInviteLinkRevocation *revocation) {
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_link = revocation.revokedLink;
            [strongSelf _updateTitle];
            [strongSelf _notifyChanged];
            [strongSelf _reload];
        }
    } error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

- (void)deletePressed
{
    __weak TGInviteLinkDetailsController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"InviteLink.DeleteLinkAlert") cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"InviteLink.DeleteAction") destructive:true completionBlock:^(bool okButtonPressed)
    {
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
            [strongSelf _delete];
    } disableKeyboardWorkaround:false];
}

- (void)_delete
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];
    __weak TGInviteLinkDetailsController *weakSelf = self;
    [_actionDisposable setDisposable:[[[[TGChatInviteLinkSignals deleteInviteLinkForPeerId:_peerId accessHash:_accessHash link:_link.link] deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:nil error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:^{
        TGInviteLinkDetailsController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            [strongSelf _notifyChanged];
            [[strongSelf navigationController] popViewControllerAnimated:true];
        }
    }]];
}

@end
