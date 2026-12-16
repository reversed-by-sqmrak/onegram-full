#import "TGPeerBoostsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TL/TLMetaScheme.h"

#import "TGBoostSignals.h"
#import "TGButtonCollectionItem.h"
#import "TGCommentCollectionItem.h"
#import "TGDatabase.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDateUtils.h"
#import "TGGroupInfoShareLinkLinkItem.h"
#import "TGHeaderCollectionItem.h"
#import "TGInterfaceManager.h"
#import "TGPresentation.h"
#import "TGStatsGraph.h"
#import "TGUserSubtitleCollectionItem.h"
#import "TGVariantCollectionItem.h"

#if __has_include("TGInviteLinkActions.h")
#import "TGInviteLinkActions.h"
#else
@interface TGInviteLinkActions : NSObject
+ (void)copyLink:(NSString *)link;
+ (void)shareLink:(NSString *)link fromController:(UIViewController *)controller sourceView:(UIView *)sourceView;
@end
#endif

@interface TGPeerBoostsController ()
{
    TGConversation *_conversation;
    bool _isBroadcast;
    TLpremium_BoostsStatus *_status;
    bool _statusLoaded;
    NSMutableArray *_boosts;
    int _boostsCount;
    NSString *_nextOffset;
    bool _loadingBoosts;
    SMetaDisposable *_statusDisposable;
    SMetaDisposable *_boostsDisposable;
    TGActivityIndicatorView *_activityIndicator;
    TGButtonCollectionItem *_shareItem;
    TGButtonCollectionItem *_loadMoreItem;
}

@end

@implementation TGPeerBoostsController

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _isBroadcast = !conversation.isChannelGroup;
        _boosts = [[NSMutableArray alloc] init];
        _statusDisposable = [[SMetaDisposable alloc] init];
        _boostsDisposable = [[SMetaDisposable alloc] init];
        
        self.title = TGLocalized(@"PeerBoosts.Title");
        
        _shareItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.ShareLink") action:@selector(sharePressed)];
        _shareItem.deselectAutomatically = true;
        
        _loadMoreItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"PeerBoosts.ShowMore") action:@selector(loadMorePressed)];
        _loadMoreItem.deselectAutomatically = true;
        
        __weak TGPeerBoostsController *weakSelf = self;
        [_statusDisposable setDisposable:[[[TGBoostSignals boostsStatusForPeerId:conversation.conversationId accessHash:conversation.accessHash] deliverOn:[SQueue mainQueue]] startWithNext:^(TLpremium_BoostsStatus *status)
        {
            __strong TGPeerBoostsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_status = status;
                strongSelf->_statusLoaded = true;
                [strongSelf _rebuild];
            }
        } error:^(id error)
        {
            __strong TGPeerBoostsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_statusLoaded = true;
                [strongSelf _rebuild];
            }
        } completed:nil]];
        
        [self _loadBoosts];
    }
    return self;
}

- (void)dealloc
{
    [_statusDisposable dispose];
    [_boostsDisposable dispose];
}

- (void)loadView
{
    [super loadView];
    
    if (!_statusLoaded)
    {
        _activityIndicator = [[TGActivityIndicatorView alloc] initWithActivityIndicatorStyle:2];
        _activityIndicator.color = self.presentation.pallete.collectionMenuSpinnerColor;
        _activityIndicator.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        _activityIndicator.frame = CGRectMake(floorf((self.view.bounds.size.width - _activityIndicator.frame.size.width) * 0.5f), floorf((self.view.bounds.size.height - _activityIndicator.frame.size.height) * 0.5f), _activityIndicator.frame.size.width, _activityIndicator.frame.size.height);
        [_activityIndicator startAnimating];
        [self.view addSubview:_activityIndicator];
    }
}

- (void)_loadBoosts
{
    if (!_loadingBoosts)
    {
        _loadingBoosts = true;
        
        __weak TGPeerBoostsController *weakSelf = self;
        SSignal *signal = [[TGBoostSignals boostsListForPeerId:_conversation.conversationId accessHash:_conversation.accessHash offset:_nextOffset limit:25] deliverOn:[SQueue mainQueue]];
        [_boostsDisposable setDisposable:[signal startWithNext:^(TLpremium_BoostsList *result)
        {
            __strong TGPeerBoostsController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            
            strongSelf->_loadingBoosts = false;
            for (id boost in result.boosts)
            {
                if ([boost isKindOfClass:[TLBoost$boost class]])
                    [strongSelf->_boosts addObject:boost];
            }
            int count = (int)result.count;
            if (count < (int)strongSelf->_boosts.count)
                count = (int)strongSelf->_boosts.count;
            strongSelf->_boostsCount = count;
            
            NSString *nextOffset = result.next_offset;
            if (nextOffset.length != 0 && result.boosts.count != 0)
                strongSelf->_nextOffset = nextOffset;
            else
                strongSelf->_nextOffset = nil;
            
            if (strongSelf->_statusLoaded)
                [strongSelf _rebuild];
        } error:^(id error)
        {
            __strong TGPeerBoostsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_loadingBoosts = false;
                strongSelf->_nextOffset = nil;
                if (strongSelf->_statusLoaded)
                    [strongSelf _rebuild];
            }
        } completed:nil]];
    }
}

- (void)loadMorePressed
{
    if (_nextOffset != nil)
        [self _loadBoosts];
}

- (void)copyPressed
{
    if (_status.boost_url.length != 0)
        [TGInviteLinkActions copyLink:_status.boost_url];
}

- (void)sharePressed
{
    if (_status.boost_url.length != 0)
        [TGInviteLinkActions shareLink:_status.boost_url fromController:self sourceView:_shareItem.view];
}

- (TGCollectionItem *)_valueItem:(NSString *)title value:(NSString *)value
{
    TGVariantCollectionItem *item = [[TGVariantCollectionItem alloc] initWithTitle:title variant:value action:NULL];
    item.selectable = false;
    item.hideArrow = true;
    return item;
}

- (NSString *)_commentForBoost:(TLBoost *)boost
{
    NSMutableArray *parts = [[NSMutableArray alloc] init];
    if (boost.multiplier >= 2)
        [parts addObject:[NSString stringWithFormat:@"×%d", boost.multiplier]];
    if ((boost.flags & 4) != 0)
        [parts addObject:TGLocalized(@"PeerBoosts.Giveaway")];
    else if ((boost.flags & 2) != 0)
        [parts addObject:TGLocalized(@"PeerBoosts.Gift")];
    if (parts.count != 0)
        return [parts componentsJoinedByString:@" · "];
    return nil;
}

- (void)_rebuild
{
    if (_activityIndicator != nil)
    {
        [_activityIndicator stopAnimating];
        [_activityIndicator removeFromSuperview];
        _activityIndicator = nil;
    }
    
    while (self.menuSections.sections.count != 0)
        [self.menuSections deleteSection:0];
    
    if (_status == nil)
    {
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:@[
            [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"PeerBoosts.Unavailable")]
        ]];
        section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
        [self.menuSections addSection:section];
        [self.collectionView reloadData];
        return;
    }
    
    NSMutableArray *overviewItems = [[NSMutableArray alloc] init];
    [overviewItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerStats.Overview")]];
    [overviewItems addObject:[self _valueItem:TGLocalized(@"PeerBoosts.Level") value:[NSString stringWithFormat:@"%d", _status.level]]];
    [overviewItems addObject:[self _valueItem:TGLocalized(@"PeerBoosts.Boosts") value:[TGStatsGraph valueString:(double)_status.boosts]]];
    if (_status.gift_boosts >= 1)
        [overviewItems addObject:[self _valueItem:TGLocalized(@"PeerBoosts.GiftBoosts") value:[TGStatsGraph valueString:(double)_status.gift_boosts]]];
    if (_status.next_level_boosts > _status.boosts)
        [overviewItems addObject:[self _valueItem:TGLocalized(@"PeerBoosts.BoostsToNextLevel") value:[TGStatsGraph valueString:(double)(_status.next_level_boosts - _status.boosts)]]];
    if ([_status.premium_audience isKindOfClass:[TLStatsPercentValue class]] && _status.premium_audience.total > 0.0)
    {
        TLStatsPercentValue *percentValue = _status.premium_audience;
        NSString *title = _isBroadcast ? TGLocalized(@"PeerBoosts.PremiumSubscribers") : TGLocalized(@"PeerBoosts.PremiumMembers");
        NSString *value = [NSString stringWithFormat:@"≈%@ (%.1f%%)", [TGStatsGraph valueString:percentValue.part], percentValue.part / percentValue.total * 100.0];
        [overviewItems addObject:[self _valueItem:title value:value]];
    }
    NSString *help = nil;
    if (_status.next_level_boosts <= _status.boosts)
    {
        help = TGLocalized(@"PeerBoosts.MaxLevelHelp");
    }
    else
    {
        NSString *format = TGLocalized(@"PeerBoosts.NextLevelHelp");
        NSString *count = [effectiveLocalization() getPluralized:@"PeerBoosts.BoostsCount" count:_status.next_level_boosts - _status.boosts];
        help = [NSString stringWithFormat:format, count, _status.level + 1];
    }
    [overviewItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:help]];
    TGCollectionMenuSection *overviewSection = [[TGCollectionMenuSection alloc] initWithItems:overviewItems];
    overviewSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
    [self.menuSections addSection:overviewSection];
    
    NSMutableArray *boostItems = [[NSMutableArray alloc] init];
    [boostItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:[effectiveLocalization() getPluralized:@"PeerBoosts.BoostsHeader" count:_boostsCount]]];
    for (TLBoost *boost in _boosts)
    {
        NSString *expires = [NSString stringWithFormat:TGLocalized(@"PeerBoosts.Expires"), [TGDateUtils stringForPreciseDate:boost.expires]];
        TGUser *user = boost.user_id != 0 ? [TGDatabaseInstance() loadUser:boost.user_id] : nil;
        if (user != nil)
        {
            int64_t uid = boost.user_id;
            TGUserSubtitleCollectionItem *item = [[TGUserSubtitleCollectionItem alloc] initWithUser:user subtitle:expires selected:^
            {
                [[TGInterfaceManager instance] navigateToProfileOfUser:uid];
            }];
            item.comment = [self _commentForBoost:boost];
            [boostItems addObject:item];
        }
        else
        {
            NSString *title = (boost.flags & 8) != 0 ? TGLocalized(@"PeerBoosts.Unclaimed") : TGLocalized(@"PeerBoosts.Giveaway");
            [boostItems addObject:[self _valueItem:title value:expires]];
        }
    }
    if (_boosts.count != 0)
    {
        if (_nextOffset != nil)
            [boostItems addObject:_loadMoreItem];
    }
    else
    {
        NSString *emptyKey = _isBroadcast ? @"PeerBoosts.EmptyChannel" : @"PeerBoosts.EmptyGroup";
        [boostItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(emptyKey)]];
    }
    TGCollectionMenuSection *boostsSection = [[TGCollectionMenuSection alloc] initWithItems:boostItems];
    boostsSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
    [self.menuSections addSection:boostsSection];
    
    NSMutableArray *prepaidItems = [[NSMutableArray alloc] init];
    for (id giveaway in _status.prepaid_giveaways)
    {
        if ([giveaway isKindOfClass:[TLPrepaidGiveaway$prepaidGiveaway class]])
        {
            TLPrepaidGiveaway$prepaidGiveaway *concrete = (TLPrepaidGiveaway$prepaidGiveaway *)giveaway;
            NSString *title = [effectiveLocalization() getPluralized:@"PeerBoosts.PrepaidPremium" count:concrete.quantity];
            NSString *value = [effectiveLocalization() getPluralized:@"PeerBoosts.Months" count:concrete.months];
            [prepaidItems addObject:[self _valueItem:title value:value]];
        }
        else if ([giveaway isKindOfClass:[TLPrepaidGiveaway$prepaidStarsGiveaway class]])
        {
            TLPrepaidGiveaway$prepaidStarsGiveaway *concrete = (TLPrepaidGiveaway$prepaidStarsGiveaway *)giveaway;
            NSString *title = [effectiveLocalization() getPluralized:@"PeerBoosts.PrepaidStars" count:(int32_t)concrete.stars];
            NSString *value = [effectiveLocalization() getPluralized:@"PeerBoosts.Winners" count:concrete.quantity];
            [prepaidItems addObject:[self _valueItem:title value:value]];
        }
    }
    if (prepaidItems.count != 0)
    {
        [prepaidItems insertObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerBoosts.PrepaidGiveaways")] atIndex:0];
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:prepaidItems];
        section.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [self.menuSections addSection:section];
    }
    
    if (_status.boost_url.length != 0)
    {
        TGGroupInfoShareLinkLinkItem *linkItem = [[TGGroupInfoShareLinkLinkItem alloc] init];
        linkItem.text = _status.boost_url;
        TGButtonCollectionItem *copyItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"GroupInfo.InviteLink.CopyLink") action:@selector(copyPressed)];
        copyItem.deselectAutomatically = true;
        NSString *helpKey = _isBroadcast ? @"PeerBoosts.LinkHelpChannel" : @"PeerBoosts.LinkHelpGroup";
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:@[
            [[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerBoosts.LinkHeader")],
            linkItem,
            copyItem,
            _shareItem,
            [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(helpKey)]
        ]];
        section.insets = UIEdgeInsetsMake(22.0f, 0.0f, 32.0f, 0.0f);
        [self.menuSections addSection:section];
    }
    else
    {
        TGCollectionMenuSection *lastSection = self.menuSections.sections.lastObject;
        if (lastSection != nil)
        {
            UIEdgeInsets insets = lastSection.insets;
            insets.bottom = 32.0f;
            insets.left = 0.0f;
            insets.right = 0.0f;
            lastSection.insets = insets;
        }
    }
    
    [self.collectionView reloadData];
}

@end
