#import "TGGroupPermissionsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGStringUtils.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGBlockVariantCollectionItem.h"
#import "TGCachedConversationData.h"
#import "TGChannelBannedRights+Telegraph.h"
#import "TGChannelMembersController.h"
#import "TGCheckCollectionItem.h"
#import "TGCollectionMenuSection.h"
#import "TGCollectionMenuSectionList.h"
#import "TGCollectionMenuView.h"
#import "TGCommentCollectionItem.h"
#import "TGConversation+Telegraph.h"
#import "TGConversationExtendedSettings.h"
#import "TGCustomAlertView.h"
#import "TGDatabase.h"
#import "TGHeaderCollectionItem.h"
#import "TGPeerSettingsSignals.h"
#import "TGSwitchCollectionItem.h"
#import "TGTelegramNetworking.h"

@interface TGConversation (TGGroupPermissionsConversation)
@property (nonatomic, strong, readonly) TGChannelBannedRights *defaultBannedRights;
@end

@interface TGCachedConversationData (TGGroupPermissionsExtendedSettings)
@property (nonatomic, strong, readonly) TGConversationExtendedSettings *extendedSettings;
@end

static NSArray *TGGroupPermissionSlowmodeValues(void)
{
    return @[@0, @10, @30, @60, @300, @900, @3600];
}

static NSArray *TGGroupPermissionBoostValues(void)
{
    return @[@1, @2, @3, @4, @5, @10];
}

static NSArray *TGGroupPermissionMediaFlags(void)
{
    return @[@0x80000, @0x100000, @120, @0x400000, @0x1000000, @0x800000, @0x200000, @128, @256];
}

static NSArray *TGGroupPermissionMediaTitles(void)
{
    return @[
        TGLocalized(@"GroupPermissions.Photos"),
        TGLocalized(@"GroupPermissions.Videos"),
        TGLocalized(@"GroupPermissions.StickersGifs"),
        TGLocalized(@"GroupPermissions.Music"),
        TGLocalized(@"GroupPermissions.Files"),
        TGLocalized(@"GroupPermissions.VoiceMessages"),
        TGLocalized(@"GroupPermissions.VideoMessages"),
        TGLocalized(@"GroupPermissions.EmbedLinks"),
        TGLocalized(@"GroupPermissions.Polls")
    ];
}

@interface TGGroupPermissionsController ()
{
    TGConversation *_conversation;
    int64_t _peerId;
    int64_t _accessHash;
    bool _isSupergroup;
    TGChannelBannedRights *_rights;
    TGChannelBannedRights *_savedRights;
    TGConversationExtendedSettings *_settings;
    bool _boostsUnrestrictEnabled;
    NSArray *_mediaFlags;
    NSArray *_mediaItems;
    TGSwitchCollectionItem *_sendTextItem;
    TGSwitchCollectionItem *_sendMediaItem;
    TGSwitchCollectionItem *_inviteItem;
    TGSwitchCollectionItem *_pinItem;
    TGSwitchCollectionItem *_changeInfoItem;
    TGSwitchCollectionItem *_topicsItem;
    TGSwitchCollectionItem *_reactionsItem;
    NSArray *_slowmodeItems;
    TGSwitchCollectionItem *_boostersItem;
    NSArray *_boostItems;
    SMetaDisposable *_settingsDisposable;
    SMetaDisposable *_saveDisposable;
    SMetaDisposable *_actionDisposable;
    STimer *_saveTimer;
}

- (bool)_isAllowed:(int32_t)flags;
- (void)_setAllowed:(bool)allowed flags:(int32_t)flags;
- (void)_updateSwitches;
- (void)_rebuild;
- (void)_scheduleSave;
- (void)_flushRights;
- (void)slowmodePressed:(TGCheckCollectionItem *)item;
- (void)boostPressed:(TGCheckCollectionItem *)item;
- (void)_setBoosters:(int32_t)count;

@end

@implementation TGGroupPermissionsController

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _peerId = conversation.conversationId;
        _accessHash = conversation.accessHash;
        _isSupergroup = TGPeerIdIsChannel(_peerId);

        TGChannelBannedRights *rights = nil;
        if ([conversation respondsToSelector:@selector(defaultBannedRights)] && conversation.defaultBannedRights != nil)
            rights = [[TGChannelBannedRights alloc] initWithFlags:[conversation.defaultBannedRights tlFlags] timeout:0];
        else
            rights = [[TGChannelBannedRights alloc] initWithFlags:0 timeout:0];
        _rights = rights;
        _savedRights = rights;

        [self setTitle:TGLocalized(@"GroupPermissions.Title")];

        _settingsDisposable = [[SMetaDisposable alloc] init];
        _saveDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];

        __weak TGGroupPermissionsController *weakSelf = self;
        TGSwitchCollectionItem *(^makeSwitch)(NSString *, int32_t) = ^TGSwitchCollectionItem *(NSString *title, int32_t flag)
        {
            TGSwitchCollectionItem *item = [[TGSwitchCollectionItem alloc] initWithTitle:title isOn:false];
            item.toggled = ^(bool value, __unused TGSwitchCollectionItem *switchItem)
            {
                TGGroupPermissionsController *strongSelf = weakSelf;
                if (strongSelf != nil)
                    [strongSelf _setAllowed:value flags:flag];
            };
            return item;
        };

        _sendTextItem = makeSwitch(TGLocalized(@"GroupPermissions.SendText"), 0x2000000);
        _sendMediaItem = makeSwitch(TGLocalized(@"GroupPermissions.SendMedia"), 0x1F801F8);

        NSArray *mediaFlags = TGGroupPermissionMediaFlags();
        NSArray *mediaTitles = TGGroupPermissionMediaTitles();
        NSMutableArray *mediaItems = [[NSMutableArray alloc] init];
        for (NSUInteger i = 0; i < mediaFlags.count; i++)
            [mediaItems addObject:makeSwitch(mediaTitles[i], [mediaFlags[i] intValue])];
        _mediaFlags = mediaFlags;
        _mediaItems = mediaItems;

        _inviteItem = makeSwitch(TGLocalized(@"GroupPermissions.AddMembers"), 0x8000);
        _pinItem = makeSwitch(TGLocalized(@"GroupPermissions.PinMessages"), 0x20000);
        _changeInfoItem = makeSwitch(TGLocalized(@"GroupPermissions.ChangeInfo"), 1024);
        _topicsItem = makeSwitch(TGLocalized(@"GroupPermissions.CreateTopics"), 0x40000);
        _reactionsItem = makeSwitch(TGLocalized(@"GroupPermissions.SendReactions"), 0x8000000);

        NSMutableArray *slowmodeItems = [[NSMutableArray alloc] init];
        for (NSNumber *value in TGGroupPermissionSlowmodeValues())
        {
            NSString *title = value.intValue != 0 ? [TGStringUtils stringForMessageTimerSeconds:value.unsignedIntegerValue] : TGLocalized(@"GroupPermissions.SlowmodeOff");
            [slowmodeItems addObject:[[TGCheckCollectionItem alloc] initWithTitle:title action:@selector(slowmodePressed:)]];
        }
        _slowmodeItems = slowmodeItems;

        _boostersItem = [[TGSwitchCollectionItem alloc] initWithTitle:TGLocalized(@"GroupPermissions.DoNotRestrictBoosters") isOn:false];
        _boostersItem.toggled = ^(bool value, __unused TGSwitchCollectionItem *item)
        {
            TGGroupPermissionsController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _setBoosters:value ? 1 : 0];
        };

        NSMutableArray *boostItems = [[NSMutableArray alloc] init];
        for (NSNumber *value in TGGroupPermissionBoostValues())
        {
            [boostItems addObject:[[TGCheckCollectionItem alloc] initWithTitle:[effectiveLocalization() getPluralized:@"GroupPermissions.Boosts" count:value.intValue] action:@selector(boostPressed:)]];
        }
        _boostItems = boostItems;

        [self _rebuild];

        [_settingsDisposable setDisposable:[[[TGDatabaseInstance() channelCachedData:_peerId] deliverOn:[SQueue mainQueue]] startWithNext:^(TGCachedConversationData *data)
        {
            TGGroupPermissionsController *strongSelf = weakSelf;
            if (strongSelf != nil && data.extendedSettings != nil)
            {
                strongSelf->_settings = data.extendedSettings;
                [strongSelf _rebuild];
            }
        }]];
    }
    return self;
}

- (void)dealloc
{
    [_settingsDisposable dispose];
    [_saveDisposable dispose];
    [_actionDisposable dispose];
    [_saveTimer invalidate];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];
    [self _flushRights];
}

- (bool)_isAllowed:(int32_t)flags
{
    return ([_rights tlFlags] & flags) == 0;
}

- (void)_setAllowed:(bool)allowed flags:(int32_t)flags
{
    int32_t currentFlags = [_rights tlFlags];
    int32_t updatedFlags = allowed ? (currentFlags & ~flags) : (currentFlags | flags);
    int32_t value = updatedFlags & ~4;
    if ((updatedFlags & 0x1F801F8) == 0x1F801F8)
        value = updatedFlags | 4;
    int32_t finalFlags = value | 2;
    if ((value & 0x2000004) != 0x2000004)
        finalFlags = value & ~2;
    _rights = [[TGChannelBannedRights alloc] initWithFlags:finalFlags timeout:0];
    [self _updateSwitches];
    [self _scheduleSave];
}

- (void)_updateSwitches
{
    _sendTextItem.isOn = [self _isAllowed:0x2000000];

    bool mediaAllowed = true;
    for (NSUInteger i = 0; i < _mediaFlags.count; i++)
    {
        int32_t flag = [_mediaFlags[i] intValue];
        bool allowed = [self _isAllowed:flag];
        [_mediaItems[i] setIsOn:allowed animated:true];
        mediaAllowed = mediaAllowed && allowed;
    }
    [_sendMediaItem setIsOn:mediaAllowed animated:true];
    [_inviteItem setIsOn:[self _isAllowed:0x8000] animated:true];
    [_pinItem setIsOn:[self _isAllowed:0x20000] animated:true];
    [_changeInfoItem setIsOn:[self _isAllowed:1024] animated:true];
    [_topicsItem setIsOn:[self _isAllowed:0x40000] animated:true];
    [_reactionsItem setIsOn:[self _isAllowed:0x8000000] animated:true];

    NSArray *slowmodeValues = TGGroupPermissionSlowmodeValues();
    for (NSUInteger i = 0; i < _slowmodeItems.count; i++)
    {
        TGCheckCollectionItem *item = _slowmodeItems[i];
        item.isChecked = [slowmodeValues[i] intValue] == _settings.slowmodeSeconds;
    }

    _boostersItem.isOn = _settings.boostsUnrestrict > 0;
    NSArray *boostValues = TGGroupPermissionBoostValues();
    for (NSUInteger i = 0; i < _boostItems.count; i++)
    {
        TGCheckCollectionItem *item = _boostItems[i];
        item.isChecked = [boostValues[i] intValue] == _settings.boostsUnrestrict;
    }
}

- (void)_rebuild
{
    while ([self menuSections].sections.count != 0)
        [[self menuSections] deleteSection:0];

    NSMutableArray *mainItems = [[NSMutableArray alloc] init];
    [mainItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"GroupPermissions.WhatCanMembersDo")]];
    [mainItems addObject:_sendTextItem];
    [mainItems addObject:_sendMediaItem];
    [mainItems addObject:_inviteItem];
    [mainItems addObject:_pinItem];
    [mainItems addObject:_changeInfoItem];
    if (_isSupergroup && (_conversation.flags & (1LL << 15)) != 0)
        [mainItems addObject:_topicsItem];
    [mainItems addObject:_reactionsItem];
    TGCollectionMenuSection *mainSection = [[TGCollectionMenuSection alloc] initWithItems:mainItems];
    mainSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
    [[self menuSections] addSection:mainSection];

    NSMutableArray *mediaSectionItems = [[NSMutableArray alloc] init];
    [mediaSectionItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"GroupPermissions.MediaHeader")]];
    [mediaSectionItems addObjectsFromArray:_mediaItems];
    TGCollectionMenuSection *mediaSection = [[TGCollectionMenuSection alloc] initWithItems:mediaSectionItems];
    mediaSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
    [[self menuSections] addSection:mediaSection];

    if (_isSupergroup)
    {
        NSMutableArray *slowmodeSectionItems = [[NSMutableArray alloc] init];
        [slowmodeSectionItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"GroupPermissions.SlowmodeHeader")]];
        [slowmodeSectionItems addObjectsFromArray:_slowmodeItems];
        [slowmodeSectionItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"GroupPermissions.SlowmodeInfo")]];
        TGCollectionMenuSection *slowmodeSection = [[TGCollectionMenuSection alloc] initWithItems:slowmodeSectionItems];
        slowmodeSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:slowmodeSection];

        if (_rights.numberOfRestrictions != 0 || _settings.slowmodeSeconds != 0)
        {
            NSMutableArray *boostSectionItems = [[NSMutableArray alloc] init];
            [boostSectionItems addObject:_boostersItem];
            if (_settings.boostsUnrestrict >= 1)
            {
                [boostSectionItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"GroupPermissions.BoostsHeader")]];
                [boostSectionItems addObjectsFromArray:_boostItems];
            }
            [boostSectionItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"GroupPermissions.DoNotRestrictBoostersInfo")]];
            TGCollectionMenuSection *boostSection = [[TGCollectionMenuSection alloc] initWithItems:boostSectionItems];
            boostSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
            [[self menuSections] addSection:boostSection];
        }

        __weak TGGroupPermissionsController *weakSelf = self;
        TGBlockVariantCollectionItem *exceptionsItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"GroupPermissions.Exceptions") variant:@"" selected:^
        {
            TGGroupPermissionsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGChannelMembersController *controller = [[TGChannelMembersController alloc] initWithConversation:strongSelf->_conversation mode:TGChannelMembersModeBannedAndRestricted];
                [[strongSelf navigationController] pushViewController:controller animated:true];
            }
        }];
        TGCollectionMenuSection *exceptionsSection = [[TGCollectionMenuSection alloc] initWithItems:@[[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"GroupPermissions.ExceptionsHeader")], exceptionsItem, [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"GroupPermissions.ExceptionsInfo")]]];
        exceptionsSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 32.0f, 0.0f);
        [[self menuSections] addSection:exceptionsSection];
    }

    [self _updateSwitches];
    [[self collectionView] reloadData];
}

- (void)_scheduleSave
{
    [_saveTimer invalidate];
    __weak TGGroupPermissionsController *weakSelf = self;
    _saveTimer = [[STimer alloc] initWithTimeout:0.8 repeat:false completion:^
    {
        TGGroupPermissionsController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf _flushRights];
    } queue:[SQueue mainQueue]];
    [_saveTimer start];
}

- (void)_flushRights
{
    [_saveTimer invalidate];
    _saveTimer = nil;

    if (![_rights isEqual:_savedRights])
    {
        _savedRights = _rights;
        [[[TGPeerSettingsSignals updateDefaultBannedRights:_rights peerId:_peerId accessHash:_accessHash] deliverOn:[SQueue mainQueue]] startWithNext:nil error:^(__unused id error)
        {
            [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
        } completed:nil];
    }
}

- (void)slowmodePressed:(TGCheckCollectionItem *)item
{
    NSUInteger index = [_slowmodeItems indexOfObject:item];
    if (index == NSNotFound)
        return;
    int32_t seconds = [TGGroupPermissionSlowmodeValues()[index] intValue];
    [_actionDisposable setDisposable:[[[TGPeerSettingsSignals updateSlowmodeSeconds:seconds peerId:_peerId accessHash:_accessHash] deliverOn:[SQueue mainQueue]] startWithNext:nil error:^(__unused id error)
    {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

- (void)boostPressed:(TGCheckCollectionItem *)item
{
    NSUInteger index = [_boostItems indexOfObject:item];
    if (index == NSNotFound)
        return;
    [self _setBoosters:[TGGroupPermissionBoostValues()[index] intValue]];
}

- (void)_setBoosters:(int32_t)count
{
    [_actionDisposable setDisposable:[[[TGPeerSettingsSignals updateBoostsToUnblockRestrictions:count peerId:_peerId accessHash:_accessHash] deliverOn:[SQueue mainQueue]] startWithNext:nil error:^(__unused id error)
    {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

@end
