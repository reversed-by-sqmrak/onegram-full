#import "TGPeerAutoDeleteController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGCachedConversationData.h"
#import "TGCustomAlertView.h"
#import "TGCheckCollectionItem.h"
#import "TGCollectionMenuSection.h"
#import "TGCommentCollectionItem.h"
#import "TGConversationExtendedSettings.h"
#import "TGDatabase.h"
#import "TGHeaderCollectionItem.h"
#import "TGPeerSettingsSignals.h"

@interface TGCachedConversationData (TGPeerAutoDeleteExtendedSettings)
@property (nonatomic, strong, readonly) TGConversationExtendedSettings *extendedSettings;
@end

static NSArray *TGPeerAutoDeletePeriods(void)
{
    return @[@0, @86400, @172800, @604800, @1209600, @2678400, @8035200, @16070400, @31536000];
}

@interface TGPeerAutoDeleteController ()
{
    TGConversation *_conversation;
    int64_t _peerId;
    int64_t _accessHash;
    bool _isBroadcast;
    int32_t _period;
    NSArray *_items;
    SMetaDisposable *_loadDisposable;
    SMetaDisposable *_actionDisposable;
}

- (void)_updateChecks;
- (void)periodPressed:(TGCheckCollectionItem *)item;

@end

@implementation TGPeerAutoDeleteController

+ (NSString *)stringForPeriod:(int32_t)period
{
    if (period > 0)
    {
        if (period == period / 31536000 * 31536000)
            return [effectiveLocalization() getPluralized:@"AutoDelete.Years" count:period / 31536000];
        if (period % 2678400 == 0)
            return [effectiveLocalization() getPluralized:@"AutoDelete.Months" count:period / 2678400];
        if (period % 604800 == 0)
            return [effectiveLocalization() getPluralized:@"AutoDelete.Weeks" count:period / 604800];
        if (period % 86400 == 0)
            return [effectiveLocalization() getPluralized:@"AutoDelete.Days" count:period / 86400];
        if (period % 3600 != 0)
        {
            int32_t minutes = period / 60;
            if (minutes <= 1)
                minutes = 1;
            return [effectiveLocalization() getPluralized:@"InviteLink.Minutes" count:minutes];
        }
        return [effectiveLocalization() getPluralized:@"InviteLink.Hours" count:period / 3600];
    }
    return TGLocalized(@"AutoDelete.Never");
}

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _peerId = conversation.conversationId;
        _accessHash = conversation.accessHash;
        _isBroadcast = TGPeerIdIsChannel(_peerId) && !conversation.isChannelGroup;

        [self setTitle:TGLocalized(@"AutoDelete.Title")];

        NSMutableArray *items = [[NSMutableArray alloc] init];
        for (NSNumber *period in TGPeerAutoDeletePeriods())
        {
            TGCheckCollectionItem *item = [[TGCheckCollectionItem alloc] initWithTitle:[TGPeerAutoDeleteController stringForPeriod:period.intValue] action:@selector(periodPressed:)];
            [items addObject:item];
        }
        _items = items;

        NSMutableArray *sectionItems = [[NSMutableArray alloc] init];
        [sectionItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"AutoDelete.Header")]];
        [sectionItems addObjectsFromArray:_items];
        [sectionItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(_isBroadcast ? @"AutoDelete.InfoChannel" : @"AutoDelete.InfoGroup")]];
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:sectionItems];
        section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
        [[self menuSections] addSection:section];

        _loadDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];

        __weak TGPeerAutoDeleteController *weakSelf = self;
        [_loadDisposable setDisposable:[[[TGDatabaseInstance() channelCachedData:_peerId] deliverOn:[SQueue mainQueue]] startWithNext:^(TGCachedConversationData *data)
        {
            TGPeerAutoDeleteController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_period = data.extendedSettings.ttlPeriod;
                [strongSelf _updateChecks];
            }
        }]];
    }
    return self;
}

- (void)dealloc
{
    [_loadDisposable dispose];
}

- (void)_updateChecks
{
    NSArray *periods = TGPeerAutoDeletePeriods();
    for (NSUInteger i = 0; i < _items.count; i++)
    {
        TGCheckCollectionItem *item = _items[i];
        item.isChecked = [periods[i] intValue] == _period;
    }
}

- (void)periodPressed:(TGCheckCollectionItem *)item
{
    NSUInteger index = [_items indexOfObject:item];
    if (index == NSNotFound)
        return;

    int32_t period = [TGPeerAutoDeletePeriods()[index] intValue];
    int32_t previousPeriod = _period;
    _period = period;
    [self _updateChecks];

    __weak TGPeerAutoDeleteController *weakSelf = self;
    [_actionDisposable setDisposable:[[[TGPeerSettingsSignals updateHistoryTtl:period peerId:_peerId accessHash:_accessHash] deliverOn:[SQueue mainQueue]] startWithNext:nil error:^(__unused id error)
    {
        TGPeerAutoDeleteController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_period = previousPeriod;
            [strongSelf _updateChecks];
        }
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Login.UnknownError") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    } completed:nil]];
}

@end
