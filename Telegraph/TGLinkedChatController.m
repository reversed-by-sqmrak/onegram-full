#import "TGLinkedChatController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGButtonCollectionItem.h"
#import "TGChannelManagementSignals.h"
#import "TGCollectionMenuSection.h"
#import "TGCollectionMenuSectionList.h"
#import "TGCollectionMenuView.h"
#import "TGCommentCollectionItem.h"
#import "TGConversationCollectionItem.h"
#import "TGConversationExtendedSettings.h"
#import "TGCustomAlertView.h"
#import "TGDatabase.h"
#import "TGGroupManagementSignals.h"
#import "TGHeaderCollectionItem.h"
#import "TGInterfaceManager.h"
#import "TGPeerSettingsSignals.h"
#import "TGTelegramNetworking.h"
#import "TGPresentation.h"
#import "TGPresentationPallete.h"

@interface TGCachedConversationData (TGLinkedChatExtendedSettings)
@property (nonatomic, strong, readonly) TGConversationExtendedSettings *extendedSettings;
@end

@interface TGLinkedChatController ()
{
    TGConversation *_conversation;
    bool _isBroadcast;
    int64_t _linkedPeerId;
    bool _loadedSettings;
    NSArray *_candidates;
    SMetaDisposable *_settingsDisposable;
    SMetaDisposable *_candidatesDisposable;
    SMetaDisposable *_actionDisposable;
}

- (void)_loadCandidates;
- (void)_rebuild;
- (void)_runAction:(SSignal *)signal;
- (SSignal *)_linkSignalForGroup:(TGConversation *)group;
- (void)_confirmLink:(TGConversation *)group;
- (void)createGroupPressed;
- (void)unlinkPressed;

@end

@implementation TGLinkedChatController

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _isBroadcast = !conversation.isChannelGroup;
        [self setTitle:TGLocalized(_isBroadcast ? @"LinkedChat.DiscussionTitle" : @"LinkedChat.ChannelTitle")];

        _settingsDisposable = [[SMetaDisposable alloc] init];
        _candidatesDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];

        __weak TGLinkedChatController *weakSelf = self;
        [_settingsDisposable setDisposable:[[[TGDatabaseInstance() channelCachedData:_conversation.conversationId] deliverOn:[SQueue mainQueue]] startWithNext:^(TGCachedConversationData *data)
        {
            TGLinkedChatController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_loadedSettings = true;
                int64_t previousLinkedPeerId = strongSelf->_linkedPeerId;
                strongSelf->_linkedPeerId = data.extendedSettings.linkedPeerId;
                if (strongSelf->_linkedPeerId == 0 && strongSelf->_isBroadcast && (previousLinkedPeerId != strongSelf->_linkedPeerId || strongSelf->_candidates == nil))
                    [strongSelf _loadCandidates];
                [strongSelf _rebuild];
            }
        }]];
    }
    return self;
}

- (void)dealloc
{
    [_settingsDisposable dispose];
    [_candidatesDisposable dispose];
    [_actionDisposable dispose];
}

- (void)_loadCandidates
{
    __weak TGLinkedChatController *weakSelf = self;
    [_candidatesDisposable setDisposable:[[[TGPeerSettingsSignals groupsForDiscussion] deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *candidates)
    {
        TGLinkedChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_candidates = candidates;
            [strongSelf _rebuild];
        }
    }]];
}

- (void)_rebuild
{
    while ([self menuSections].sections.count != 0)
        [[self menuSections] deleteSection:0];

    if (!_loadedSettings)
    {
        [[self collectionView] reloadData];
        return;
    }

    if (_linkedPeerId != 0)
    {
        TGConversation *linkedConversation = [TGDatabaseInstance() loadConversationWithId:_linkedPeerId];
        if (linkedConversation != nil)
        {
            TGConversationCollectionItem *conversationItem = [[TGConversationCollectionItem alloc] initWithConversation:linkedConversation];
            conversationItem.selected = ^(TGConversation *conversation)
            {
                [[TGInterfaceManager instance] navigateToConversationWithId:conversation.conversationId conversation:conversation];
            };

            NSString *info = _isBroadcast ? @"LinkedChat.LinkedGroupInfo" : @"LinkedChat.LinkedChannelInfo";
            NSString *message = [NSString stringWithFormat:TGLocalized(info), linkedConversation.chatTitle];

            TGHeaderCollectionItem *header = [[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(_isBroadcast ? @"LinkedChat.GroupHeader" : @"LinkedChat.ChannelHeader")];
            TGCommentCollectionItem *comment = [[TGCommentCollectionItem alloc] initWithFormattedText:message];
            TGCollectionMenuSection *linkedSection = [[TGCollectionMenuSection alloc] initWithItems:@[header, conversationItem, comment]];
            linkedSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
            [[self menuSections] addSection:linkedSection];

            TGButtonCollectionItem *unlinkItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(_isBroadcast ? @"LinkedChat.UnlinkGroup" : @"LinkedChat.UnlinkChannel") action:@selector(unlinkPressed)];
            unlinkItem.titleColor = [self presentation].pallete.collectionMenuDestructiveColor;
            unlinkItem.deselectAutomatically = true;
            TGCollectionMenuSection *unlinkSection = [[TGCollectionMenuSection alloc] initWithItems:@[unlinkItem]];
            unlinkSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 32.0f, 0.0f);
            [[self menuSections] addSection:unlinkSection];
        }
    }
    else
    {
        if (_isBroadcast)
        {
            NSMutableArray *items = [[NSMutableArray alloc] init];
            [items addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"LinkedChat.SelectGroupHeader")]];

            TGButtonCollectionItem *createItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"LinkedChat.CreateGroup") action:@selector(createGroupPressed)];
            createItem.titleColor = [self presentation].pallete.collectionMenuAccentColor;
            createItem.deselectAutomatically = true;
            [items addObject:createItem];

            __weak TGLinkedChatController *weakSelf = self;
            for (TGConversation *candidate in _candidates)
            {
                TGConversationCollectionItem *item = [[TGConversationCollectionItem alloc] initWithConversation:candidate];
                item.selected = ^(TGConversation *conversation)
                {
                    TGLinkedChatController *strongSelf = weakSelf;
                    if (strongSelf != nil)
                        [strongSelf _confirmLink:conversation];
                };
                [items addObject:item];
            }

            [items addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"LinkedChat.SelectGroupInfo")]];
            TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:items];
            section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
            [[self menuSections] addSection:section];
        }
        else
        {
            TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:@[[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"LinkedChat.NoChannel")]]];
            section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
            [[self menuSections] addSection:section];
        }
    }

    [[self collectionView] reloadData];
}

- (void)_runAction:(SSignal *)signal
{
    TGProgressWindow *progressWindow = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [progressWindow show:true];

    [_actionDisposable setDisposable:[[[signal deliverOn:[SQueue mainQueue]] onDispose:^{
        TGDispatchOnMainThread(^{
            [progressWindow dismiss:true];
        });
    }] startWithNext:nil error:^(id error) {
        NSString *errorText = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
        NSString *messageText = nil;
        if ([errorText isEqualToString:@"LINK_NOT_MODIFIED"])
            messageText = TGLocalized(@"LinkedChat.ErrorNotModified");
        else if ([errorText isEqualToString:@"CHAT_ADMIN_REQUIRED"])
            messageText = TGLocalized(@"LinkedChat.ErrorAdminRequired");
        else
            messageText = TGLocalized(@"Login.UnknownError");
        [TGCustomAlertView presentAlertWithTitle:nil message:messageText cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

- (SSignal *)_linkSignalForGroup:(TGConversation *)group
{
    int64_t channelPeerId = 0;
    int64_t channelAccessHash = 0;
    if (_isBroadcast)
    {
        channelPeerId = _conversation.conversationId;
        channelAccessHash = _conversation.accessHash;
    }
    else
    {
        channelPeerId = _linkedPeerId;
        channelAccessHash = [TGDatabaseInstance() loadConversationWithId:_linkedPeerId].accessHash;
    }

    int64_t groupPeerId = group.conversationId;
    SSignal *groupSignal = nil;
    if (TGPeerIdIsChannel(groupPeerId))
        groupSignal = [SSignal single:group];
    else
        groupSignal = [[TGGroupManagementSignals migrateGroup:groupPeerId] take:1];

    return [groupSignal mapToSignal:^SSignal *(TGConversation *conversation)
    {
        if (![conversation isKindOfClass:[TGConversation class]] || !TGPeerIdIsChannel(conversation.conversationId))
            return [SSignal fail:nil];

        SSignal *linkSignal = [TGPeerSettingsSignals setDiscussionGroupPeerId:conversation.conversationId groupAccessHash:conversation.accessHash forChannelPeerId:channelPeerId channelAccessHash:channelAccessHash previousGroupPeerId:0];
        return [linkSignal catch:^SSignal *(id error)
        {
            NSString *errorText = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
            if ([errorText isEqualToString:@"MEGAGROUP_PREHISTORY_HIDDEN"])
                return [[TGChannelManagementSignals togglePreHistoryHidden:conversation.conversationId accessHash:conversation.accessHash enabled:false] then:linkSignal];
            return [SSignal fail:error];
        }];
    }];
}

- (void)_confirmLink:(TGConversation *)group
{
    NSString *format = group.username.length != 0 ? @"LinkedChat.ConfirmPublic" : @"LinkedChat.Confirm";
    NSString *message = [NSString stringWithFormat:TGLocalized(format), group.chatTitle, _conversation.chatTitle];
    __weak TGLinkedChatController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:message cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"LinkedChat.LinkGroup") completionBlock:^(bool okButtonPressed)
    {
        TGLinkedChatController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
            [strongSelf _runAction:[strongSelf _linkSignalForGroup:group]];
    }];
}

- (void)createGroupPressed
{
    NSString *newGroupTitle = [NSString stringWithFormat:TGLocalized(@"LinkedChat.NewGroupTitle"), _conversation.chatTitle];
    NSString *message = [NSString stringWithFormat:TGLocalized(@"LinkedChat.CreateGroupConfirm"), newGroupTitle];
    __weak TGLinkedChatController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:message cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"LinkedChat.CreateAction") completionBlock:^(bool okButtonPressed)
    {
        TGLinkedChatController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
        {
            [strongSelf _runAction:[[[TGChannelManagementSignals makeChannelWithTitle:newGroupTitle about:@"" group:true] take:1] mapToSignal:^SSignal *(TGConversation *conversation)
            {
                TGLinkedChatController *controller = weakSelf;
                if (controller != nil)
                    return [controller _linkSignalForGroup:conversation];
                return [SSignal complete];
            }]];
        }
    }];
}

- (void)unlinkPressed
{
    NSString *message = TGLocalized(_isBroadcast ? @"LinkedChat.UnlinkGroupConfirm" : @"LinkedChat.UnlinkChannelConfirm");
    __weak TGLinkedChatController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:message cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"LinkedChat.UnlinkAction") destructive:true completionBlock:^(bool okButtonPressed)
    {
        TGLinkedChatController *strongSelf = weakSelf;
        if (strongSelf == nil || !okButtonPressed)
            return;

        int64_t channelPeerId = 0;
        int64_t channelAccessHash = 0;
        int64_t groupPeerId = 0;
        if (strongSelf->_isBroadcast)
        {
            channelPeerId = strongSelf->_conversation.conversationId;
            channelAccessHash = strongSelf->_conversation.accessHash;
            groupPeerId = strongSelf->_linkedPeerId;
        }
        else
        {
            channelPeerId = strongSelf->_linkedPeerId;
            channelAccessHash = [TGDatabaseInstance() loadConversationWithId:strongSelf->_linkedPeerId].accessHash;
            groupPeerId = strongSelf->_conversation.conversationId;
        }
        [strongSelf _runAction:[TGPeerSettingsSignals setDiscussionGroupPeerId:0 groupAccessHash:0 forChannelPeerId:channelPeerId channelAccessHash:channelAccessHash previousGroupPeerId:groupPeerId]];
    } disableKeyboardWorkaround:false];
}

@end
