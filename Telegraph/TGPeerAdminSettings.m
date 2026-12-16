#import "TGPeerAdminSettings.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGNavigationBar.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGStringUtils.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignal+Timing.h"
#import "TGBlockVariantCollectionItem.h"
#import "TGCachedConversationData.h"
#import "TGChatReactionSettings.h"
#import "TGChannelBannedRights+Telegraph.h"
#import "TGChannelGroupHistoryController.h"
#import "TGChannelManagementSignals.h"
#import "TGChannelMembersController.h"
#import "TGConversationExtendedSettings.h"
#import "TGCustomAlertView.h"
#import "TGDatabase.h"
#import "TGGroupPermissionsController.h"
#import "TGInterfaceManager.h"
#import "TGInviteLinksController.h"
#import "TGJoinRequestsController.h"
#import "TGLinkedChatController.h"
#import "TGPeerAppearanceController.h"
#import "TGPeerAutoDeleteController.h"
#import "TGPeerBoostsController.h"
#import "TGPeerReactionsController.h"
#import "TGPeerSettingsSignals.h"
#import "TGPeerSettingsSignals.h"
#import "TGPeerStatsController.h"
#import "TGSetupChannelAfterCreationController.h"
#import "TGTelegramNetworking.h"
#import "TGSwitchCollectionItem.h"
#import "TGVariantCollectionItem.h"

@interface TGConversation (TGPeerAdminSettingsProperties)
@property (nonatomic, strong, readonly) TGChannelBannedRights *defaultBannedRights;
@property (nonatomic, readonly) int32_t boostLevel;
@end

@interface TGCachedConversationData (TGPeerAdminSettingsExtendedSettings)
@property (nonatomic, strong, readonly) TGConversationExtendedSettings *extendedSettings;
@end

static bool TGPeerAdminConversationIsForum(TGConversation *conversation)
{
    return (conversation.flags & (1LL << 15)) != 0;
}

static bool TGPeerAdminConversationSignatureProfiles(TGConversation *conversation)
{
    return (conversation.flags & (1LL << 23)) != 0;
}

static bool TGPeerAdminConversationAutotranslation(TGConversation *conversation)
{
    return (conversation.flags & (1LL << 24)) != 0;
}

static NSArray *TGPeerAdminPermissionFlags(void)
{
    return @[@0x2000000, @0x80000, @0x100000, @0x8, @0x400000, @0x1000000, @0x800000, @0x200000, @0x80, @0x100, @0x8000, @0x20000, @0x400, @0x40000, @0x8000000];
}

@interface TGPeerAdminSettings ()
{
    int64_t _peerIdValue;
    __weak TGViewController *_parentController;
    TGCachedConversationData *_cachedData;
    TGBlockVariantCollectionItem *_typeItem;
    TGBlockVariantCollectionItem *_invitesItem;
    TGBlockVariantCollectionItem *_linkedItem;
    TGBlockVariantCollectionItem *_reactionsItem;
    TGBlockVariantCollectionItem *_appearanceItem;
    TGBlockVariantCollectionItem *_autoDeleteItem;
    TGBlockVariantCollectionItem *_historyItem;
    TGSwitchCollectionItem *_topicsItem;
    TGSwitchCollectionItem *_signaturesItem;
    TGSwitchCollectionItem *_profilesItem;
    TGSwitchCollectionItem *_autotranslateItem;
    TGBlockVariantCollectionItem *_permissionsItem;
    TGBlockVariantCollectionItem *_adminsItem;
    TGBlockVariantCollectionItem *_membersItem;
    TGBlockVariantCollectionItem *_removedItem;
    TGBlockVariantCollectionItem *_requestsItem;
    TGBlockVariantCollectionItem *_logItem;
    TGBlockVariantCollectionItem *_statsItem;
    TGBlockVariantCollectionItem *_boostsItem;
    TGSwitchCollectionItem *_antispamItem;
    TGSwitchCollectionItem *_hideMembersItem;
    NSString *_layoutSignature;
    SMetaDisposable *_cachedDataDisposable;
    SMetaDisposable *_actionDisposable;
    TGConversation *_conversation;
    void (^_layoutChanged)(void);
}

@end

@implementation TGPeerAdminSettings

- (instancetype)initWithPeerId:(int64_t)peerId conversation:(TGConversation *)conversation parentController:(TGViewController *)parentController
{
    self = [super init];
    if (self != nil)
    {
        _peerIdValue = peerId;
        _conversation = conversation;
        _parentController = parentController;

        _cachedDataDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];

        __weak TGPeerAdminSettings *weakSelf = self;

        _typeItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized([self _isBroadcast] ? @"PeerAdmin.ChannelType" : @"PeerAdmin.GroupType") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _openType];
        }];
        _invitesItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"InviteLink.Title") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGInviteLinksController *controller = [[TGInviteLinksController alloc] initWithPeerId:strongSelf->_peerIdValue accessHash:[strongSelf accessHash] adminId:0];
                [strongSelf _push:controller];
            }
        }];
        _linkedItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized([self _isBroadcast] ? @"LinkedChat.DiscussionTitle" : @"LinkedChat.ChannelTitle") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGLinkedChatController *controller = [[TGLinkedChatController alloc] initWithConversation:strongSelf->_conversation];
                [strongSelf _push:controller];
            }
        }];
        _reactionsItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.Title") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGPeerReactionsController *controller = [[TGPeerReactionsController alloc] initWithConversation:strongSelf->_conversation];
                [strongSelf _push:controller];
            }
        }];
        _appearanceItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.Title") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGPeerAppearanceController *controller = [[TGPeerAppearanceController alloc] initWithConversation:strongSelf->_conversation];
                [strongSelf _push:controller];
            }
        }];
        _autoDeleteItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"AutoDelete.Title") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGPeerAutoDeleteController *controller = [[TGPeerAutoDeleteController alloc] initWithConversation:strongSelf->_conversation];
                [strongSelf _push:controller];
            }
        }];
        _historyItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.GroupHistory") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGChannelGroupHistoryController *controller = [[TGChannelGroupHistoryController alloc] initWithConversation:strongSelf->_conversation];
                [strongSelf _presentModal:controller];
            }
        }];

        _topicsItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAdmin.Topics") isOn:false];
        _topicsItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _runToggle:[TGPeerSettingsSignals toggleForum:value tabs:false peerId:strongSelf->_peerIdValue accessHash:strongSelf.accessHash] item:item value:value];
        };
        _signaturesItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"Channel.SignMessages") isOn:false];
        _signaturesItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *switchItem)
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _runToggle:[TGPeerSettingsSignals toggleSignatures:value profiles:value && TGPeerAdminConversationSignatureProfiles(strongSelf->_conversation) peerId:strongSelf->_peerIdValue accessHash:strongSelf.accessHash] item:switchItem value:value];
        };
        _profilesItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAdmin.ShowAuthorProfiles") isOn:false];
        _profilesItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _runToggle:[TGPeerSettingsSignals toggleSignatures:true profiles:value peerId:strongSelf->_peerIdValue accessHash:strongSelf.accessHash] item:item value:value];
        };
        _autotranslateItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAdmin.Autotranslate") isOn:false];
        _autotranslateItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _runToggle:[TGPeerSettingsSignals toggleAutotranslation:value peerId:strongSelf->_peerIdValue accessHash:strongSelf.accessHash] item:item value:value];
        };
        _permissionsItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"GroupPermissions.Title") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGGroupPermissionsController *controller = [[TGGroupPermissionsController alloc] initWithConversation:strongSelf->_conversation];
                [strongSelf _push:controller];
            }
        }];
        _adminsItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAdmin.Administrators") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGChannelMembersController *controller = [[TGChannelMembersController alloc] initWithConversation:strongSelf->_conversation mode:TGChannelMembersModeAdmins];
                [strongSelf _push:controller];
            }
        }];
        _membersItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized([self _isBroadcast] ? @"PeerAdmin.Subscribers" : @"PeerAdmin.Members") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGChannelMembersController *controller = [[TGChannelMembersController alloc] initWithConversation:strongSelf->_conversation mode:TGChannelMembersModeMembers];
                [strongSelf _push:controller];
            }
        }];
        _removedItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAdmin.RemovedUsers") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGChannelMembersController *controller = [[TGChannelMembersController alloc] initWithConversation:strongSelf->_conversation mode:TGChannelMembersModeBannedAndRestricted];
                [strongSelf _push:controller];
            }
        }];
        _requestsItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"JoinRequests.Title") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGJoinRequestsController *controller = [[TGJoinRequestsController alloc] initWithPeerId:strongSelf->_peerIdValue accessHash:strongSelf.accessHash];
                [strongSelf _push:controller];
            }
        }];
        _logItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAdmin.RecentActions") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
                [[TGInterfaceManager instance] navigateToChannelLogWithConversation:strongSelf->_conversation animated:true];
        }];
        _statsItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerStats.Title") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGPeerStatsController *controller = [[TGPeerStatsController alloc] initWithConversation:strongSelf->_conversation];
                [strongSelf _push:controller];
            }
        }];
        _boostsItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerBoosts.Title") variant:@"" selected:^
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGPeerBoostsController *controller = [[TGPeerBoostsController alloc] initWithConversation:strongSelf->_conversation];
                [strongSelf _push:controller];
            }
        }];
        _antispamItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAdmin.Antispam") isOn:false];
        _antispamItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _runToggle:[TGPeerSettingsSignals toggleAntispam:value peerId:strongSelf->_peerIdValue accessHash:strongSelf.accessHash] item:item value:value];
        };
        _hideMembersItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAdmin.HideMembers") isOn:false];
        _hideMembersItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _runToggle:[TGPeerSettingsSignals toggleParticipantsHidden:value peerId:strongSelf->_peerIdValue accessHash:strongSelf.accessHash] item:item value:value];
        };

        [self _updateValues];

        [_cachedDataDisposable setDisposable:[[[TGDatabaseInstance() channelCachedData:_peerIdValue] deliverOn:[SQueue mainQueue]] startWithNext:^(TGCachedConversationData *data)
        {
            TGPeerAdminSettings *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_cachedData = data;
                [strongSelf _updateValues];
            }
        }]];
    }
    return self;
}

- (void)dealloc
{
    [_cachedDataDisposable dispose];
    [_actionDisposable dispose];
}

- (int64_t)peerId
{
    return _peerIdValue;
}

- (int64_t)accessHash
{
    return _conversation.accessHash;
}

- (void)updateConversation:(TGConversation *)conversation
{
    _conversation = conversation;
    [self _updateValues];
}

- (bool)_isChannel
{
    return TGPeerIdIsChannel(_peerIdValue);
}

- (bool)_isBroadcast
{
    return [self _isChannel] && !_conversation.isChannelGroup;
}

- (bool)_isCreator
{
    if ([self _isChannel])
        return _conversation.channelRole == TGChannelRoleCreator;
    return _conversation.isCreator;
}

- (bool)_isAdmin
{
    if ([self _isCreator])
        return true;
    if ([self _isChannel])
        return [_conversation.channelAdminRights hasAnyRights];
    return _conversation.isAdmin;
}

- (bool)_hasRight:(int32_t)right
{
    if ([self _isCreator])
        return true;
    if ([self _isChannel])
        return (_conversation.channelAdminRights.tlFlags & right) != 0;
    return _conversation.isAdmin;
}

- (NSString *)_countString:(int32_t)count
{
    if (count <= 0)
        return @"";
    return [NSString stringWithFormat:@"%d", count];
}

- (void)_updateValues
{
    TGConversationExtendedSettings *settings = _cachedData.extendedSettings;
    bool isBroadcast = [self _isBroadcast];

    _typeItem.title = TGLocalized(isBroadcast ? @"PeerAdmin.ChannelType" : @"PeerAdmin.GroupType");
    _linkedItem.title = TGLocalized(isBroadcast ? @"LinkedChat.DiscussionTitle" : @"LinkedChat.ChannelTitle");
    _membersItem.title = TGLocalized(isBroadcast ? @"PeerAdmin.Subscribers" : @"PeerAdmin.Members");
    _typeItem.variant = TGLocalized(_conversation.username.length != 0 ? @"Channel.Setup.TypePublic" : @"Channel.Setup.TypePrivate");

    if (settings.linkedPeerId != 0)
    {
        TGConversation *linkedConversation = [TGDatabaseInstance() loadConversationWithId:settings.linkedPeerId];
        if (linkedConversation != nil)
            _linkedItem.variant = linkedConversation.chatTitle;
        else if (isBroadcast)
            _linkedItem.variant = TGLocalized(@"PeerAdmin.LinkedAdd");
        else
            _linkedItem.variant = @"";
    }
    else
    {
        _linkedItem.variant = isBroadcast ? TGLocalized(@"PeerAdmin.LinkedAdd") : @"";
    }

    TGChatReactionSettings *reactions = settings.reactions;
    if (reactions != nil && reactions.mode != 1)
    {
        if (reactions.mode == 2)
            _reactionsItem.variant = [NSString stringWithFormat:@"%d", (int32_t)(reactions.emojis.count - reactions.customEmojiIds.count)];
        else
            _reactionsItem.variant = TGLocalized(@"PeerReactions.NoneShort");
    }
    else
    {
        _reactionsItem.variant = TGLocalized(@"PeerReactions.AllShort");
    }

    _autoDeleteItem.variant = [TGPeerAutoDeleteController stringForPeriod:settings.ttlPeriod];
    _historyItem.variant = TGLocalized(_cachedData.preHistory ? @"GroupInfo.GroupHistoryVisible" : @"GroupInfo.GroupHistoryHidden");
    _appearanceItem.variant = @"";

    [_topicsItem setIsOn:TGPeerAdminConversationIsForum(_conversation) animated:false];
    [_signaturesItem setIsOn:_conversation.signaturesEnabled animated:false];
    [_profilesItem setIsOn:TGPeerAdminConversationSignatureProfiles(_conversation) animated:false];
    [_autotranslateItem setIsOn:TGPeerAdminConversationAutotranslation(_conversation) animated:false];
    [_antispamItem setIsOn:settings.antispam animated:false];
    [_hideMembersItem setIsOn:settings.participantsHidden animated:false];

    TGChannelBannedRights *defaultBannedRights = nil;
    if ([_conversation respondsToSelector:@selector(defaultBannedRights)])
        defaultBannedRights = _conversation.defaultBannedRights;
    int32_t allowedCount = 15;
    if (defaultBannedRights != nil)
    {
        int32_t flags = [defaultBannedRights tlFlags];
        for (NSNumber *flag in TGPeerAdminPermissionFlags())
        {
            if ((flags & [flag intValue]) != 0)
                allowedCount--;
        }
    }
    _permissionsItem.variant = [NSString stringWithFormat:@"%d/%d", allowedCount, 15];
    _adminsItem.variant = [self _countString:_cachedData.managementCount];
    _membersItem.variant = [self _countString:_cachedData.memberCount];
    _removedItem.variant = [self _countString:_cachedData.blacklistCount];
    _requestsItem.variant = [self _countString:settings.requestsPending];

    int32_t boostLevel = 0;
    if ([_conversation respondsToSelector:@selector(boostLevel)])
        boostLevel = _conversation.boostLevel;
    if (boostLevel <= 0)
        _boostsItem.variant = @"";
    else
        _boostsItem.variant = [NSString stringWithFormat:TGLocalized(@"PeerBoosts.LevelShort"), boostLevel];

    NSString *layoutSignature = [NSString stringWithFormat:@"%d_%d_%d_%d_%d", settings.requestsPending > 0, settings.canViewStats, _conversation.signaturesEnabled, [self _isAdmin], settings.linkedPeerId != 0];
    if (_layoutSignature != nil && ![_layoutSignature isEqualToString:layoutSignature] && _layoutChanged != nil)
    {
        _layoutSignature = layoutSignature;
        _layoutChanged();
    }
    else
    {
        _layoutSignature = layoutSignature;
    }
}

- (NSArray *)settingsItems
{
    NSMutableArray *items = [[NSMutableArray alloc] init];
    TGConversationExtendedSettings *settings = _cachedData.extendedSettings;
    bool isChannel = [self _isChannel];
    bool isBroadcast = [self _isBroadcast];
    bool hasRight1 = [self _hasRight:1];

    if (isChannel && [self _isCreator])
        [items addObject:_typeItem];
    if ([self _hasRight:32])
        [items addObject:_invitesItem];

    bool notChannel = !isChannel;
    bool hideChannelSettings = notChannel || !hasRight1;
    if (!hideChannelSettings)
    {
        if (isBroadcast || settings.linkedPeerId != 0)
            [items addObject:_linkedItem];
    }
    if (hasRight1)
        [items addObject:_reactionsItem];
    if (!hideChannelSettings)
        [items addObject:_appearanceItem];
    if (hasRight1 || [self _hasRight:8])
        [items addObject:_autoDeleteItem];

    if (!isBroadcast && isChannel && hasRight1)
    {
        if (_conversation.username.length == 0 && settings.linkedPeerId == 0)
            [items addObject:_historyItem];
        [items addObject:_topicsItem];
    }

    if (isBroadcast && hasRight1)
    {
        [items addObject:_signaturesItem];
        if (_conversation.signaturesEnabled)
            [items addObject:_profilesItem];
    }

    if (isBroadcast && [self _isCreator])
        [items addObject:_autotranslateItem];

    return items;
}

- (NSArray *)managementItems
{
    NSMutableArray *items = [[NSMutableArray alloc] init];
    TGConversationExtendedSettings *settings = _cachedData.extendedSettings;
    bool isChannel = [self _isChannel];
    bool isBroadcast = [self _isBroadcast];

    if (!isBroadcast && [self _hasRight:16])
        [items addObject:_permissionsItem];

    if (isChannel && [self _isAdmin])
    {
        [items addObject:_adminsItem];
        [items addObject:_membersItem];
        if ([self _hasRight:16])
            [items addObject:_removedItem];
    }

    if (settings.requestsPending >= 1 && [self _hasRight:32])
        [items addObject:_requestsItem];

    if (isChannel)
    {
        if ([self _isAdmin])
            [items addObject:_logItem];
        if (settings.canViewStats)
            [items addObject:_statsItem];
        if ([self _isAdmin])
            [items addObject:_boostsItem];

        if (!isBroadcast)
        {
            if ([self _hasRight:8])
                [items addObject:_antispamItem];
            if ([self _hasRight:16])
                [items addObject:_hideMembersItem];
        }
    }
    return items;
}

- (void)_push:(TGViewController *)controller
{
    TGViewController *parentController = _parentController;
    if (parentController != nil && controller != nil)
        [[parentController navigationController] pushViewController:controller animated:true];
}

- (void)_presentModal:(TGViewController *)controller
{
    TGViewController *parentController = _parentController;
    if (parentController != nil && controller != nil)
    {
        TGNavigationController *navigationController = [TGNavigationController navigationControllerWithControllers:@[controller] navigationBarClass:[TGWhiteNavigationBar class]];
        if ([parentController inPopover])
        {
            [navigationController setModalPresentationStyle:UIModalPresentationFormSheet];
            navigationController.presentationStyle = TGNavigationControllerPresentationStyleInFormSheet;
        }
        [parentController presentViewController:navigationController animated:true completion:nil];
    }
}

- (void)_openType
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];

    __weak TGPeerAdminSettings *weakSelf = self;
    int64_t peerId = _peerIdValue;
    int64_t accessHash = _conversation.accessHash;
    SSignal *signal = [[[TGDatabaseInstance() channelCachedData:_peerIdValue] take:1] mapToSignal:^SSignal *(TGCachedConversationData *data)
    {
        NSString *privateLink = data.privateLink;
        if (privateLink.length != 0)
            return [SSignal single:privateLink];
        return [TGChannelManagementSignals exportChannelInvitationLink:peerId accessHash:accessHash];
    }];
    signal = [[[signal deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] timeout:5.0 onQueue:[SQueue mainQueue] orSignal:[SSignal fail:nil]];
    [_actionDisposable setDisposable:[signal startWithNext:^(NSString *link) {
        TGPeerAdminSettings *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            TGSetupChannelAfterCreationController *controller = [[TGSetupChannelAfterCreationController alloc] initWithConversation:strongSelf->_conversation exportedLink:link modal:true conversationsToDeleteForPublicUsernames:@[] checkConversationsToDeleteForPublicUsernames:true];
            [strongSelf _presentModal:controller];
        }
    } error:^(__unused id error) {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

- (void)_runToggle:(SSignal *)signal item:(TGSwitchCollectionItem *)item value:(bool)value
{
    __weak TGSwitchCollectionItem *weakItem = item;
    __weak TGPeerAdminSettings *weakSelf = self;
    [_actionDisposable setDisposable:[[signal deliverOn:[SQueue mainQueue]] startWithNext:nil error:^(id error)
    {
        TGSwitchCollectionItem *strongItem = weakItem;
        [strongItem setIsOn:!value animated:true];
        NSString *errorText = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
        NSString *messageText = TGLocalized(@"Login.UnknownError");
        if ([errorText hasPrefix:@"BOOSTS_REQUIRED"] || [errorText hasPrefix:@"CHAT_LEVEL"])
            messageText = TGLocalized(@"PeerAdmin.ErrorBoostsRequired");
        else if ([errorText isEqualToString:@"PARTICIPANTS_TOO_FEW"])
            messageText = TGLocalized(@"PeerAdmin.ErrorTooFewMembers");
        [TGCustomAlertView presentAlertWithTitle:nil message:messageText cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
        TGPeerAdminSettings *strongSelf = weakSelf;
        (void)strongSelf;
    } completed:nil]];
}

@end
