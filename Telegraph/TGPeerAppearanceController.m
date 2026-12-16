#import "TGPeerAppearanceController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TL/TLMetaScheme.h"

#import "TGCachedConversationData.h"
#import "TGConversationExtendedSettings.h"
#import "TGDatabase.h"
#if __has_include("TGPeerSettingsSignals.h")
#import "TGPeerSettingsSignals.h"
#else
@interface TGPeerSettingsSignals : NSObject
+ (SSignal *)updateColorId:(int)colorId backgroundEmojiId:(int64_t)backgroundEmojiId forProfile:(bool)forProfile peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)updateEmojiStatusDocumentId:(int64_t)documentId until:(int)until peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)setEmojiPack:(TGStickerPackIdReference *)emojiPack peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
@end
#endif

#import "TGBlockVariantCollectionItem.h"
#import "TGButtonCollectionItem.h"
#import "TGCheckCollectionItem.h"
#import "TGCommentCollectionItem.h"
#import "TGHeaderCollectionItem.h"
#import "TGPeerAppearanceSignals.h"
#import "TGPeerBoostsController.h"
#import "TGPeerColorOption.h"
#import "TGPeerColorPickerCollectionItem.h"
#import "TGPresentation.h"
#import "TGCustomAlertView.h"
#import "TGCustomEmojiPickerController.h"
#import "TGCustomEmojiSignals.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"
#import "TGTelegramNetworking.h"

@interface TGConversation (TGPeerAppearance)
@property (nonatomic) int32_t boostLevel;
@property (nonatomic) int32_t profileColorId;
@property (nonatomic) int64_t backgroundEmojiId;
@property (nonatomic) int64_t profileBackgroundEmojiId;
@property (nonatomic) int64_t emojiStatusDocumentId;
@end

@interface TGCachedConversationData (TGPeerAppearance)
- (TGConversationExtendedSettings *)extendedSettings;
@end

@interface TGCustomEmojiPack (TGPeerAppearance)
@property (nonatomic, readonly) int64_t accessHash;
@property (nonatomic, strong, readonly) NSString *shortName;
@end

@interface TGPeerAppearanceController ()
{
    TGConversation *_conversation;
    bool _isBroadcast;
    int _nameColorId;
    int64_t _backgroundEmojiId;
    int _profileColorId;
    int64_t _profileBackgroundEmojiId;
    int64_t _emojiStatusDocumentId;
    TGStickerPackIdReference *_emojiPack;
    NSArray *_nameColors;
    NSArray *_profileColors;
    NSArray *_emojiPacks;
    NSArray *_emojiPackItems;
    TGPeerColorPickerCollectionItem *_nameColorItem;
    TGBlockVariantCollectionItem *_backgroundEmojiItem;
    TGPeerColorPickerCollectionItem *_profileColorItem;
    TGBlockVariantCollectionItem *_profileEmojiItem;
    TGButtonCollectionItem *_resetProfileItem;
    TGBlockVariantCollectionItem *_emojiStatusItem;
    TGCheckCollectionItem *_noEmojiPackItem;
    SMetaDisposable *_dataDisposable;
    SMetaDisposable *_actionDisposable;
}

@end

@implementation TGPeerAppearanceController

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _isBroadcast = !conversation.isChannelGroup;
        _nameColorId = conversation.nameColorId;
        _backgroundEmojiId = conversation.backgroundEmojiId;
        _profileColorId = conversation.profileColorId;
        _profileBackgroundEmojiId = conversation.profileBackgroundEmojiId;
        _emojiStatusDocumentId = conversation.emojiStatusDocumentId;
        
        _dataDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];
        
        self.title = TGLocalized(@"PeerAppearance.Title");
        
        __weak TGPeerAppearanceController *weakSelf = self;
        
        _nameColorItem = [[TGPeerColorPickerCollectionItem alloc] init];
        _nameColorItem.broadcast = _isBroadcast;
        _nameColorItem.currentLevel = conversation.boostLevel;
        _nameColorItem.selectedColorId = _nameColorId;
        _nameColorItem.optionSelected = ^(TGPeerColorOption *option)
        {
            __strong TGPeerAppearanceController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _nameColorSelected:option];
        };
        
        _backgroundEmojiItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.ReplyBackgroundEmoji") variant:@"" selected:^
        {
            __strong TGPeerAppearanceController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _pickEmoji:false];
        }];
        
        _profileColorItem = [[TGPeerColorPickerCollectionItem alloc] init];
        _profileColorItem.broadcast = _isBroadcast;
        _profileColorItem.currentLevel = conversation.boostLevel;
        _profileColorItem.selectedColorId = _profileColorId;
        _profileColorItem.optionSelected = ^(TGPeerColorOption *option)
        {
            __strong TGPeerAppearanceController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _profileColorSelected:option];
        };
        
        _profileEmojiItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.ProfileEmoji") variant:@"" selected:^
        {
            __strong TGPeerAppearanceController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _pickEmoji:true];
        }];
        
        _resetProfileItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.ResetProfileColor") action:@selector(resetProfilePressed)];
        _resetProfileItem.titleColor = self.presentation.pallete.collectionMenuDestructiveColor;
        _resetProfileItem.deselectAutomatically = true;
        
        _emojiStatusItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.EmojiStatus") variant:@"" selected:^
        {
            __strong TGPeerAppearanceController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _pickEmojiStatus];
        }];
        
        _noEmojiPackItem = [[TGCheckCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.NoEmojiPack") action:NULL];
        
        SSignal *emojiPackSignal = [[[TGDatabaseInstance() channelCachedData:conversation.conversationId] take:1] map:^id(TGCachedConversationData *data)
        {
            return data.extendedSettings.emojiPack;
        }];
        
        SSignal *emojiPacksSignal = nil;
        if (_isBroadcast)
        {
            emojiPacksSignal = [SSignal single:@[]];
        }
        else
        {
            emojiPacksSignal = [[SSignal single:@[]] then:[[TGCustomEmojiSignals installedPacks] catch:^SSignal *(id error)
            {
                return [SSignal single:@[]];
            }]];
        }
        
        SSignal *nameColorsSignal = [[TGPeerAppearanceSignals nameColors] catch:^SSignal *(id error)
        {
            return [SSignal single:@[]];
        }];
        SSignal *profileColorsSignal = [[TGPeerAppearanceSignals profileColors] catch:^SSignal *(id error)
        {
            return [SSignal single:@[]];
        }];
        
        SSignal *combinedSignal = [SSignal combineSignals:@[nameColorsSignal, profileColorsSignal, emojiPackSignal, emojiPacksSignal]];
        [_dataDisposable setDisposable:[[combinedSignal deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *results)
        {
            __strong TGPeerAppearanceController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            
            strongSelf->_nameColors = results[0];
            strongSelf->_profileColors = results[1];
            id emojiPack = results[2];
            strongSelf->_emojiPack = [emojiPack isKindOfClass:[TGStickerPackIdReference class]] ? emojiPack : nil;
            id emojiPacks = results[3];
            strongSelf->_emojiPacks = [emojiPacks isKindOfClass:[NSArray class]] ? emojiPacks : @[];
            [strongSelf _rebuild];
        }]];
        
        [self _rebuild];
    }
    return self;
}

- (void)dealloc
{
    [_actionDisposable dispose];
    [_dataDisposable dispose];
}

- (NSString *)_emojiVariant:(int64_t)emojiId
{
    return emojiId != 0 ? TGLocalized(@"PeerAppearance.EmojiSet") : TGLocalized(@"PeerAppearance.EmojiNone");
}

- (void)_updateItems
{
    _nameColorItem.options = _nameColors;
    _nameColorItem.selectedColorId = _nameColorId;
    _profileColorItem.options = _profileColors;
    _profileColorItem.selectedColorId = _profileColorId;
    _backgroundEmojiItem.variant = [self _emojiVariant:_backgroundEmojiId];
    _profileEmojiItem.variant = [self _emojiVariant:_profileBackgroundEmojiId];
    _emojiStatusItem.variant = [self _emojiVariant:_emojiStatusDocumentId];
    _noEmojiPackItem.isChecked = _emojiPack == nil;
    
    for (NSUInteger index = 0; index < _emojiPacks.count; index++)
    {
        TGCustomEmojiPack *pack = _emojiPacks[index];
        TGCheckCollectionItem *item = index < _emojiPackItems.count ? _emojiPackItems[index] : nil;
        bool checked = false;
        if (_emojiPack != nil)
            checked = _emojiPack.packId == pack.packId;
        item.isChecked = checked;
    }
}

- (void)_rebuild
{
    while (self.menuSections.sections.count != 0)
        [self.menuSections deleteSection:0];
    
    if (_isBroadcast && _nameColors.count != 0)
    {
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:@[
            [[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.NameColor")],
            _nameColorItem,
            _backgroundEmojiItem,
            [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"PeerAppearance.NameColorHelp")]
        ]];
        section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
        [self.menuSections addSection:section];
    }
    
    if (_profileColors.count != 0)
    {
        NSMutableArray *items = [[NSMutableArray alloc] initWithArray:@[
            [[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.ProfileColor")],
            _profileColorItem,
            _profileEmojiItem
        ]];
        if (_profileColorId > -1 || _profileBackgroundEmojiId != 0)
            [items addObject:_resetProfileItem];
        NSString *helpKey = _isBroadcast ? @"PeerAppearance.ProfileColorHelpChannel" : @"PeerAppearance.ProfileColorHelpGroup";
        [items addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(helpKey)]];
        
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:items];
        section.insets = UIEdgeInsetsMake(self.menuSections.sections.count == 0 ? 32.0f : 22.0f, 0.0f, 0.0f, 0.0f);
        [self.menuSections addSection:section];
    }
    
    NSString *statusHelpKey = _isBroadcast ? @"PeerAppearance.EmojiStatusHelpChannel" : @"PeerAppearance.EmojiStatusHelpGroup";
    TGCollectionMenuSection *statusSection = [[TGCollectionMenuSection alloc] initWithItems:@[
        _emojiStatusItem,
        [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(statusHelpKey)]
    ]];
    statusSection.insets = UIEdgeInsetsMake(self.menuSections.sections.count == 0 ? 32.0f : 22.0f, 0.0f, _isBroadcast ? 32.0f : 0.0f, 0.0f);
    [self.menuSections addSection:statusSection];
    
    if (!_isBroadcast)
    {
        NSMutableArray *items = [[NSMutableArray alloc] init];
        [items addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerAppearance.EmojiPack")]];
        [items addObject:_noEmojiPackItem];
        
        NSMutableArray *packItems = [[NSMutableArray alloc] init];
        for (TGCustomEmojiPack *pack in _emojiPacks)
        {
            TGCheckCollectionItem *item = [[TGCheckCollectionItem alloc] initWithTitle:pack.title action:@selector(emojiPackPressed:)];
            [packItems addObject:item];
            [items addObject:item];
        }
        _emojiPackItems = packItems;
        
        [items addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"PeerAppearance.EmojiPackHelp")]];
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:items];
        section.insets = UIEdgeInsetsMake(22.0f, 0.0f, 32.0f, 0.0f);
        [self.menuSections addSection:section];
    }
    
    [self _updateItems];
    [self.collectionView reloadData];
}

- (void)_runAction:(SSignal *)signal applied:(void (^)(void))applied
{
    TGProgressWindow *window = [[TGProgressWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    [window show:true];
    
    __weak TGPeerAppearanceController *weakSelf = self;
    SSignal *deliveredSignal = [[signal deliverOn:[SQueue mainQueue]] onDispose:^
    {
        TGDispatchOnMainThread(^
        {
            [window dismiss:true];
        });
    }];
    
    [_actionDisposable setDisposable:[deliveredSignal startWithNext:nil error:^(id error)
    {
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        
        NSString *errorType = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
        if ([errorType hasPrefix:@"BOOSTS_REQUIRED"] || [errorType hasPrefix:@"CHAT_LEVEL"])
        {
            [strongSelf _presentBoostsRequired:0];
        }
        else
        {
            [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
        }
    } completed:^
    {
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            if (applied != nil)
                applied();
            [strongSelf _rebuild];
        }
    }]];
}

- (void)_presentBoostsRequired:(int)level
{
    NSString *message = nil;
    if (level <= 0)
    {
        message = TGLocalized(@"PeerAdmin.ErrorBoostsRequired");
    }
    else
    {
        message = [NSString stringWithFormat:TGLocalized(@"PeerAppearance.LevelRequired"), level];
    }
    
    __weak TGPeerAppearanceController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:message cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"PeerBoosts.Title") completionBlock:^(bool okButtonPressed)
    {
        if (!okButtonPressed)
            return;
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            TGPeerBoostsController *controller = [[TGPeerBoostsController alloc] initWithConversation:strongSelf->_conversation];
            [strongSelf.navigationController pushViewController:controller animated:true];
        }
    }];
}

- (bool)_checkLevel:(TGPeerColorOption *)option
{
    int requiredLevel = [option minLevelForBroadcast:_isBroadcast];
    if (requiredLevel > _conversation.boostLevel)
    {
        [self _presentBoostsRequired:requiredLevel];
        return false;
    }
    return true;
}

- (void)_nameColorSelected:(TGPeerColorOption *)option
{
    if (option.colorId == _nameColorId || ![self _checkLevel:option])
        return;
    
    __weak TGPeerAppearanceController *weakSelf = self;
    SSignal *signal = [TGPeerSettingsSignals updateColorId:option.colorId backgroundEmojiId:_backgroundEmojiId forProfile:false peerId:_conversation.conversationId accessHash:_conversation.accessHash];
    [self _runAction:signal applied:^
    {
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf != nil)
            strongSelf->_nameColorId = option.colorId;
    }];
}

- (void)_profileColorSelected:(TGPeerColorOption *)option
{
    if (option.colorId == _profileColorId || ![self _checkLevel:option])
        return;
    
    __weak TGPeerAppearanceController *weakSelf = self;
    SSignal *signal = [TGPeerSettingsSignals updateColorId:option.colorId backgroundEmojiId:_profileBackgroundEmojiId forProfile:true peerId:_conversation.conversationId accessHash:_conversation.accessHash];
    [self _runAction:signal applied:^
    {
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf != nil)
            strongSelf->_profileColorId = option.colorId;
    }];
}

- (void)resetProfilePressed
{
    __weak TGPeerAppearanceController *weakSelf = self;
    SSignal *signal = [TGPeerSettingsSignals updateColorId:-1 backgroundEmojiId:0 forProfile:true peerId:_conversation.conversationId accessHash:_conversation.accessHash];
    [self _runAction:signal applied:^
    {
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_profileColorId = -1;
            strongSelf->_profileBackgroundEmojiId = 0;
        }
    }];
}

- (void)_pickEmoji:(bool)profile
{
    int64_t emojiId = profile ? _profileBackgroundEmojiId : _backgroundEmojiId;
    TGCustomEmojiPickerController *controller = [[TGCustomEmojiPickerController alloc] initWithTitle:TGLocalized(profile ? @"PeerAppearance.ProfileEmoji" : @"PeerAppearance.ReplyBackgroundEmoji") removeTitle:emojiId != 0 ? TGLocalized(@"PeerAppearance.EmojiRemove") : nil featuredTitle:nil featuredDocumentIds:nil];
    
    __weak TGPeerAppearanceController *weakSelf = self;
    controller.completion = ^(int64_t documentId)
    {
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        
        [strongSelf.navigationController popToViewController:strongSelf animated:true];
        if (documentId != emojiId)
        {
            int colorId = profile ? strongSelf->_profileColorId : strongSelf->_nameColorId;
            SSignal *signal = [TGPeerSettingsSignals updateColorId:colorId backgroundEmojiId:documentId forProfile:profile peerId:strongSelf->_conversation.conversationId accessHash:strongSelf->_conversation.accessHash];
            [strongSelf _runAction:signal applied:^
            {
                __strong TGPeerAppearanceController *innerSelf = weakSelf;
                if (innerSelf == nil)
                    return;
                if (profile)
                    innerSelf->_profileBackgroundEmojiId = documentId;
                else
                    innerSelf->_backgroundEmojiId = documentId;
            }];
        }
    };
    [self.navigationController pushViewController:controller animated:true];
}

- (void)_pickEmojiStatus
{
    SSignal *featuredSignal = [[TGPeerAppearanceSignals channelDefaultEmojiStatusIds] catch:^SSignal *(id error)
    {
        return [SSignal single:@[]];
    }];
    TGCustomEmojiPickerController *controller = [[TGCustomEmojiPickerController alloc] initWithTitle:TGLocalized(@"PeerAppearance.EmojiStatus") removeTitle:_emojiStatusDocumentId != 0 ? TGLocalized(@"PeerAppearance.EmojiRemove") : nil featuredTitle:TGLocalized(@"PeerAppearance.DefaultStatuses") featuredDocumentIds:featuredSignal];
    
    __weak TGPeerAppearanceController *weakSelf = self;
    controller.completion = ^(int64_t documentId)
    {
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        
        [strongSelf.navigationController popToViewController:strongSelf animated:true];
        if (documentId != strongSelf->_emojiStatusDocumentId)
        {
            SSignal *signal = [TGPeerSettingsSignals updateEmojiStatusDocumentId:documentId until:0 peerId:strongSelf->_conversation.conversationId accessHash:strongSelf->_conversation.accessHash];
            [strongSelf _runAction:signal applied:^
            {
                __strong TGPeerAppearanceController *innerSelf = weakSelf;
                if (innerSelf != nil)
                    innerSelf->_emojiStatusDocumentId = documentId;
            }];
        }
    };
    [self.navigationController pushViewController:controller animated:true];
}

- (void)emojiPackPressed:(TGCheckCollectionItem *)item
{
    TGStickerPackIdReference *packReference = nil;
    NSUInteger index = [_emojiPackItems indexOfObject:item];
    if (index != NSNotFound && index < _emojiPacks.count)
    {
        TGCustomEmojiPack *pack = _emojiPacks[index];
        int64_t accessHash = [pack respondsToSelector:@selector(accessHash)] ? pack.accessHash : 0;
        NSString *shortName = [pack respondsToSelector:@selector(shortName)] ? pack.shortName : nil;
        packReference = [[TGStickerPackIdReference alloc] initWithPackId:pack.packId packAccessHash:accessHash shortName:shortName];
    }
    
    bool shouldApply = false;
    TGStickerPackIdReference *selectedPack = packReference;
    if (selectedPack == nil)
        shouldApply = _emojiPack != nil;
    else
        shouldApply = _emojiPack == nil || selectedPack.packId != _emojiPack.packId;
    if (!shouldApply)
        return;
    
    __weak TGPeerAppearanceController *weakSelf = self;
    SSignal *signal = [TGPeerSettingsSignals setEmojiPack:selectedPack peerId:_conversation.conversationId accessHash:_conversation.accessHash];
    [self _runAction:signal applied:^
    {
        __strong TGPeerAppearanceController *strongSelf = weakSelf;
        if (strongSelf != nil)
            strongSelf->_emojiPack = selectedPack;
    }];
}

@end
