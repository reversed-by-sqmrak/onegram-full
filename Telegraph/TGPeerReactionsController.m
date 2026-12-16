#import "TGPeerReactionsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGCachedConversationData.h"
#import "TGChatReactionSettings.h"
#import "TGCheckCollectionItem.h"
#import "TGCollectionMenuSection.h"
#import "TGCollectionMenuView.h"
#import "TGCollectionMenuSectionList.h"
#import "TGCommentCollectionItem.h"
#import "TGConversationExtendedSettings.h"
#import "TGCustomAlertView.h"
#import "TGDatabase.h"
#import "TGHeaderCollectionItem.h"
#import "TGPeerSettingsSignals.h"
#import "TGSwitchCollectionItem.h"

@interface TGCachedConversationData (TGPeerReactionsExtendedSettings)
@property (nonatomic, strong, readonly) TGConversationExtendedSettings *extendedSettings;
@end

static NSArray *TGPeerReactionLimits(void)
{
    return @[@1, @2, @3, @5, @7, @11];
}

@interface TGPeerReactionsController ()
{
    TGConversation *_conversation;
    int64_t _peerId;
    int64_t _accessHash;
    bool _isBroadcast;
    TGChatReactionSettings *_initialSettings;
    int32_t _mode;
    bool _allowCustom;
    NSMutableArray *_selectedEmojis;
    NSArray *_customEmojiIds;
    int32_t _limit;
    bool _paidEnabled;
    NSArray *_availableEmojis;
    bool _loadedSettings;
    TGCheckCollectionItem *_allItem;
    TGCheckCollectionItem *_someItem;
    TGCheckCollectionItem *_noneItem;
    TGSwitchCollectionItem *_allowCustomItem;
    TGSwitchCollectionItem *_paidItem;
    NSArray *_limitItems;
    NSMutableDictionary *_emojiItems;
    SMetaDisposable *_loadDisposable;
}

- (void)_applySettings:(TGChatReactionSettings *)settings availableEmojis:(NSArray *)availableEmojis;
- (TGCollectionItem *)_itemForEmoji:(NSString *)emoji;
- (void)_rebuild;
- (void)_save;
- (void)allPressed;
- (void)somePressed;
- (void)nonePressed;
- (void)limitPressed:(TGCheckCollectionItem *)item;

@end

@implementation TGPeerReactionsController

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _peerId = conversation.conversationId;
        _accessHash = conversation.accessHash;
        _isBroadcast = TGPeerIdIsChannel(_peerId) && !conversation.isChannelGroup;

        _selectedEmojis = [[NSMutableArray alloc] init];
        _emojiItems = [[NSMutableDictionary alloc] init];
        _limit = 11;

        [self setTitle:TGLocalized(@"PeerReactions.Title")];

        _allItem = [[TGCheckCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.All") action:@selector(allPressed)];
        _someItem = [[TGCheckCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.Some") action:@selector(somePressed)];
        _noneItem = [[TGCheckCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.None") action:@selector(nonePressed)];

        __weak TGPeerReactionsController *weakSelf = self;

        _allowCustomItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.AllowCustom") isOn:false];
        _allowCustomItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGPeerReactionsController *strongSelf = weakSelf;
            if (strongSelf != nil)
                strongSelf->_allowCustom = value;
        };

        _paidItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.Paid") isOn:false];
        _paidItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGPeerReactionsController *strongSelf = weakSelf;
            if (strongSelf != nil)
                strongSelf->_paidEnabled = value;
        };

        NSMutableArray *limitItems = [[NSMutableArray alloc] init];
        for (NSNumber *limit in TGPeerReactionLimits())
        {
            TGCheckCollectionItem *item = [[TGCheckCollectionItem alloc] initWithTitle:[NSString stringWithFormat:@"%d", limit.intValue] action:@selector(limitPressed:)];
            [limitItems addObject:item];
        }
        _limitItems = limitItems;

        _loadDisposable = [[SMetaDisposable alloc] init];

        SSignal *settingsSignal = [[TGDatabaseInstance() channelCachedData:_peerId] take:1];
        SSignal *emojisSignal = [[TGPeerSettingsSignals availableReactionEmojis] catch:^SSignal *(__unused id error)
        {
            return [SSignal single:@[]];
        }];
        [_loadDisposable setDisposable:[[[SSignal combineSignals:@[settingsSignal, emojisSignal]] deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *values)
        {
            TGPeerReactionsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGCachedConversationData *data = [values[0] isKindOfClass:[TGCachedConversationData class]] ? values[0] : nil;
                [strongSelf _applySettings:data.extendedSettings.reactions availableEmojis:values[1]];
            }
        }]];
    }
    return self;
}

- (void)dealloc
{
    [_loadDisposable dispose];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];
    [self _save];
}

- (void)_applySettings:(TGChatReactionSettings *)settings availableEmojis:(NSArray *)availableEmojis
{
    _initialSettings = settings;
    _loadedSettings = true;
    _mode = settings != nil ? settings.mode : 1;
    _allowCustom = settings.allowCustom;
    [_selectedEmojis removeAllObjects];
    if (settings != nil)
        [_selectedEmojis addObjectsFromArray:settings.emojis];
    _customEmojiIds = settings.customEmojiIds;
    _limit = settings.limit >= 1 ? settings.limit : 11;
    _paidEnabled = settings.paidEnabled;

    NSMutableArray *emojis = [[NSMutableArray alloc] initWithArray:availableEmojis ?: @[]];
    for (NSString *emoji in _selectedEmojis)
    {
        if (![emojis containsObject:emoji])
            [emojis addObject:emoji];
    }
    _availableEmojis = emojis;

    [_allowCustomItem setIsOn:_allowCustom animated:false];
    [_paidItem setIsOn:_paidEnabled animated:false];
    [self _rebuild];
}

- (TGCollectionItem *)_itemForEmoji:(NSString *)emoji
{
    TGSwitchCollectionItem *item = _emojiItems[emoji];
    if (item == nil)
    {
        item = [[TGSwitchCollectionItem alloc] initWithTitle:emoji isOn:false];
        __weak TGPeerReactionsController *weakSelf = self;
        item.toggled = ^(bool value, __unused TGSwitchCollectionItem *switchItem)
        {
            TGPeerReactionsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                if (value)
                {
                    if (![strongSelf->_selectedEmojis containsObject:emoji])
                        [strongSelf->_selectedEmojis addObject:emoji];
                }
                else
                {
                    [strongSelf->_selectedEmojis removeObject:emoji];
                }
            }
        };
        _emojiItems[emoji] = item;
    }
    [item setIsOn:[_selectedEmojis containsObject:emoji] animated:false];
    return item;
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

    _allItem.isChecked = _mode == 1;
    _someItem.isChecked = _mode == 2;
    _noneItem.isChecked = _mode == 0;

    NSString *infoText = nil;
    if (_mode == 2)
        infoText = _isBroadcast ? @"PeerReactions.SomeInfoChannel" : @"PeerReactions.SomeInfoGroup";
    else if (_mode == 1)
        infoText = _isBroadcast ? @"PeerReactions.AllInfoChannel" : @"PeerReactions.AllInfoGroup";
    else
        infoText = _isBroadcast ? @"PeerReactions.NoneInfoChannel" : @"PeerReactions.NoneInfoGroup";

    NSMutableArray *availableItems = [[NSMutableArray alloc] init];
    [availableItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.AvailableHeader")]];
    [availableItems addObject:_allItem];
    [availableItems addObject:_someItem];
    [availableItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(infoText)]];
    TGCollectionMenuSection *availableSection = [[TGCollectionMenuSection alloc] initWithItems:availableItems];
    availableSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
    [[self menuSections] addSection:availableSection];

    if (_mode == 1 && !_isBroadcast)
    {
        TGCollectionMenuSection *allowCustomSection = [[TGCollectionMenuSection alloc] initWithItems:@[_allowCustomItem, [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"PeerReactions.AllowCustomInfo")]]];
        allowCustomSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:allowCustomSection];
    }

    if (_mode != 0)
    {
        NSMutableArray *limitSectionItems = [[NSMutableArray alloc] init];
        [limitSectionItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.LimitHeader")]];
        NSArray *limits = TGPeerReactionLimits();
        for (NSUInteger i = 0; i < _limitItems.count; i++)
        {
            TGCheckCollectionItem *item = _limitItems[i];
            item.isChecked = [limits[i] intValue] == _limit;
            [limitSectionItems addObject:item];
        }
        [limitSectionItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(_isBroadcast ? @"PeerReactions.LimitInfoChannel" : @"PeerReactions.LimitInfoGroup")]];
        TGCollectionMenuSection *limitSection = [[TGCollectionMenuSection alloc] initWithItems:limitSectionItems];
        limitSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:limitSection];
    }

    if (_isBroadcast && _mode != 0)
    {
        TGCollectionMenuSection *paidSection = [[TGCollectionMenuSection alloc] initWithItems:@[_paidItem, [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"PeerReactions.PaidInfo")]]];
        paidSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:paidSection];
    }

    if (_mode == 2)
    {
        NSMutableArray *emojiSectionItems = [[NSMutableArray alloc] init];
        [emojiSectionItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerReactions.EmojiHeader")]];
        for (NSString *emoji in _availableEmojis)
            [emojiSectionItems addObject:[self _itemForEmoji:emoji]];
        if (_customEmojiIds.count != 0)
            [emojiSectionItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:[effectiveLocalization() getPluralized:@"PeerReactions.CustomKept" count:(int32_t)_customEmojiIds.count]]];
        TGCollectionMenuSection *emojiSection = [[TGCollectionMenuSection alloc] initWithItems:emojiSectionItems];
        emojiSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 32.0f, 0.0f);
        [[self menuSections] addSection:emojiSection];
    }

    [[self collectionView] reloadData];
}

- (void)allPressed
{
    _mode = 1;
    [self _rebuild];
}

- (void)somePressed
{
    _mode = 2;
    [self _rebuild];
}

- (void)nonePressed
{
    _mode = 0;
    [self _rebuild];
}

- (void)limitPressed:(TGCheckCollectionItem *)item
{
    NSUInteger index = [_limitItems indexOfObject:item];
    if (index == NSNotFound)
        return;
    _limit = [TGPeerReactionLimits()[index] intValue];
    NSArray *limits = TGPeerReactionLimits();
    for (NSUInteger i = 0; i < _limitItems.count; i++)
    {
        TGCheckCollectionItem *limitItem = _limitItems[i];
        limitItem.isChecked = [limits[i] intValue] == _limit;
    }
}

- (void)_save
{
    if (!_loadedSettings)
        return;

    NSMutableArray *selected = [[NSMutableArray alloc] init];
    for (NSString *emoji in _availableEmojis)
    {
        if ([_selectedEmojis containsObject:emoji])
            [selected addObject:emoji];
    }

    TGChatReactionSettings *settings = nil;
    if (_mode == 2 && (selected.count != 0 || _customEmojiIds.count != 0))
    {
        settings = [[TGChatReactionSettings alloc] initWithMode:2 allowCustom:false emojis:selected customEmojiIds:_customEmojiIds limit:_limit paidEnabled:_paidEnabled];
    }
    else
    {
        int32_t mode = _mode == 2 ? 0 : _mode;
        bool allowCustom = mode == 1 ? _allowCustom : false;
        settings = [[TGChatReactionSettings alloc] initWithMode:mode allowCustom:allowCustom emojis:@[] customEmojiIds:@[] limit:_limit paidEnabled:_paidEnabled];
    }

    if (![settings isEqual:_initialSettings])
    {
        _initialSettings = settings;
        [[[TGPeerSettingsSignals updateReactions:settings peerId:_peerId accessHash:_accessHash] deliverOn:[SQueue mainQueue]] startWithNext:nil error:^(__unused id error)
        {
            [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
        } completed:nil];
    }
}

@end
