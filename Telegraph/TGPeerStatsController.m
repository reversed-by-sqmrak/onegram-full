#import "TGPeerStatsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDateUtils.h"

#import "TL/TLMetaScheme.h"

#import "TGBlockVariantCollectionItem.h"
#import "TGCommentCollectionItem.h"
#import "TGDatabase.h"
#import "TGHeaderCollectionItem.h"
#import "TGInterfaceManager.h"
#import "TGMessageStatsController.h"
#import "TGPresentation.h"
#import "TGStatsGraph.h"
#import "TGStatsGraphCollectionItem.h"
#import "TGStatsSignals.h"
#import "TGUserSubtitleCollectionItem.h"
#import "TGVariantCollectionItem.h"

@interface TGPeerStatsController ()
{
    TGConversation *_conversation;
    bool _isBroadcast;
    int _datacenterId;
    bool _loaded;
    NSString *_errorText;
    id _stats;
    SMetaDisposable *_loadDisposable;
    SDisposableSet *_graphDisposables;
    TGActivityIndicatorView *_activityIndicator;
}

@end

@implementation TGPeerStatsController

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _isBroadcast = !conversation.isChannelGroup;
        _loadDisposable = [[SMetaDisposable alloc] init];
        _graphDisposables = [[SDisposableSet alloc] init];
        
        self.title = TGLocalized(@"PeerStats.Title");
        
        bool isBroadcast = _isBroadcast;
        bool dark = [TGPresentation current].pallete.isDark;
        int64_t conversationId = conversation.conversationId;
        int64_t accessHash = conversation.accessHash;
        
        __weak TGPeerStatsController *weakSelf = self;
        SSignal *datacenterSignal = [TGStatsSignals datacenterIdForPeerId:conversationId];
        SSignal *statsSignal = [datacenterSignal mapToSignal:^SSignal *(NSNumber *datacenterNumber)
        {
            int datacenterId = [datacenterNumber intValue];
            SSignal *signal = nil;
            if (isBroadcast)
                signal = [TGStatsSignals broadcastStatsForPeerId:conversationId accessHash:accessHash datacenterId:datacenterId dark:dark];
            else
                signal = [TGStatsSignals megagroupStatsForPeerId:conversationId accessHash:accessHash datacenterId:datacenterId dark:dark];
            
            return [signal mapToSignal:^SSignal *(id stats)
            {
                return [[TGStatsSignals datacenterIdForPeerId:conversationId] map:^id(NSNumber *updatedDatacenter)
                {
                    return @[stats, updatedDatacenter];
                }];
            }];
        }];
        
        [_loadDisposable setDisposable:[[statsSignal deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *results)
        {
            __strong TGPeerStatsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_stats = results[0];
                strongSelf->_datacenterId = [results[1] intValue];
                strongSelf->_loaded = true;
                [strongSelf _rebuild];
            }
        } error:^(id error)
        {
            __strong TGPeerStatsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_loaded = true;
                strongSelf->_errorText = TGLocalized(@"PeerStats.Unavailable");
                [strongSelf _rebuild];
            }
        } completed:nil]];
    }
    return self;
}

- (void)dealloc
{
    [_loadDisposable dispose];
    [_graphDisposables dispose];
}

- (void)loadView
{
    [super loadView];
    
    if (!_loaded)
    {
        _activityIndicator = [[TGActivityIndicatorView alloc] initWithActivityIndicatorStyle:2];
        _activityIndicator.color = self.presentation.pallete.collectionMenuSpinnerColor;
        _activityIndicator.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        _activityIndicator.frame = CGRectMake(floorf((self.view.bounds.size.width - _activityIndicator.frame.size.width) * 0.5f), floorf((self.view.bounds.size.height - _activityIndicator.frame.size.height) * 0.5f), _activityIndicator.frame.size.width, _activityIndicator.frame.size.height);
        [_activityIndicator startAnimating];
        [self.view addSubview:_activityIndicator];
    }
}

- (TGCollectionItem *)_valueItem:(NSString *)title value:(NSString *)value
{
    TGVariantCollectionItem *item = [[TGVariantCollectionItem alloc] initWithTitle:title variant:value action:NULL];
    item.selectable = false;
    item.hideArrow = true;
    return item;
}

- (void)_addAbsValue:(TLStatsAbsValueAndPrev *)value title:(NSString *)title items:(NSMutableArray *)items
{
    if (value != nil)
        [items addObject:[self _valueItem:title value:[TGStatsGraph valueString:value.current previous:value.previous]]];
}

- (void)_addGraph:(TLStatsGraph *)graph title:(NSString *)title
{
    if (graph == nil || [graph isKindOfClass:[TLStatsGraph$statsGraphError class]])
        return;
    
    TGStatsGraphCollectionItem *graphItem = [[TGStatsGraphCollectionItem alloc] init];
    graphItem.placeholderText = TGLocalized(@"PeerStats.Loading");
    TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:@[
        [[TGHeaderCollectionItem alloc] initWithTitle:title],
        graphItem
    ]];
    section.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
    [self.menuSections addSection:section];
    
    __weak TGPeerStatsController *weakSelf = self;
    __weak TGStatsGraphCollectionItem *weakGraphItem = graphItem;
    SSignal *signal = [[TGStatsSignals graph:graph peerId:_conversation.conversationId datacenterId:_datacenterId] deliverOn:[SQueue mainQueue]];
    [_graphDisposables add:[signal startWithNext:^(TGStatsGraph *result)
    {
        __strong TGPeerStatsController *strongSelf = weakSelf;
        __strong TGStatsGraphCollectionItem *strongGraphItem = weakGraphItem;
        if (strongSelf != nil && strongGraphItem != nil)
        {
            strongGraphItem.graph = result;
            [strongSelf.collectionLayout invalidateLayout];
            [strongSelf.collectionView layoutSubviews];
        }
    } error:^(id error)
    {
        __strong TGStatsGraphCollectionItem *strongGraphItem = weakGraphItem;
        if (strongGraphItem != nil)
            strongGraphItem.placeholderText = TGLocalized(@"PeerStats.GraphUnavailable");
    } completed:nil]];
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
    
    if (_errorText == nil)
    {
        NSMutableArray *overviewItems = [[NSMutableArray alloc] init];
        TLStatsDateRangeDays *period = nil;
        if ([_stats isKindOfClass:[TLstats_BroadcastStats class]])
        {
            TLstats_BroadcastStats *stats = (TLstats_BroadcastStats *)_stats;
            period = stats.period;
            [self _addAbsValue:stats.followers title:TGLocalized(@"PeerStats.Followers") items:overviewItems];
            if ([stats.enabled_notifications isKindOfClass:[TLStatsPercentValue class]] && stats.enabled_notifications.total > 0.0)
            {
                NSString *value = [NSString stringWithFormat:@"%.1f%%", stats.enabled_notifications.part / stats.enabled_notifications.total * 100.0];
                [overviewItems addObject:[self _valueItem:TGLocalized(@"PeerStats.EnabledNotifications") value:value]];
            }
            [self _addAbsValue:stats.views_per_post title:TGLocalized(@"PeerStats.ViewsPerPost") items:overviewItems];
            [self _addAbsValue:stats.shares_per_post title:TGLocalized(@"PeerStats.SharesPerPost") items:overviewItems];
            [self _addAbsValue:stats.reactions_per_post title:TGLocalized(@"PeerStats.ReactionsPerPost") items:overviewItems];
            [self _addAbsValue:stats.views_per_story title:TGLocalized(@"PeerStats.ViewsPerStory") items:overviewItems];
            [self _addAbsValue:stats.shares_per_story title:TGLocalized(@"PeerStats.SharesPerStory") items:overviewItems];
            [self _addAbsValue:stats.reactions_per_story title:TGLocalized(@"PeerStats.ReactionsPerStory") items:overviewItems];
        }
        else if ([_stats isKindOfClass:[TLstats_MegagroupStats class]])
        {
            TLstats_MegagroupStats *stats = (TLstats_MegagroupStats *)_stats;
            period = stats.period;
            [self _addAbsValue:stats.members title:TGLocalized(@"PeerStats.Members") items:overviewItems];
            [self _addAbsValue:stats.messages title:TGLocalized(@"PeerStats.Messages") items:overviewItems];
            [self _addAbsValue:stats.viewers title:TGLocalized(@"PeerStats.Viewers") items:overviewItems];
            [self _addAbsValue:stats.posters title:TGLocalized(@"PeerStats.Posters") items:overviewItems];
        }
        
        if (overviewItems.count != 0)
        {
            [overviewItems insertObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerStats.Overview")] atIndex:0];
            if (period != nil)
            {
                NSString *periodText = [NSString stringWithFormat:TGLocalized(@"PeerStats.Period"), [TGDateUtils stringForPreciseDate:period.min_date], [TGDateUtils stringForPreciseDate:period.max_date]];
                [overviewItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:periodText]];
            }
            TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:overviewItems];
            section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
            [self.menuSections addSection:section];
        }
        
        [_graphDisposables dispose];
        _graphDisposables = [[SDisposableSet alloc] init];
        
        if ([_stats isKindOfClass:[TLstats_BroadcastStats class]])
        {
            TLstats_BroadcastStats *stats = (TLstats_BroadcastStats *)_stats;
            [self _addGraph:stats.growth_graph title:TGLocalized(@"PeerStats.GrowthGraph")];
            [self _addGraph:stats.followers_graph title:TGLocalized(@"PeerStats.FollowersGraph")];
            [self _addGraph:stats.mute_graph title:TGLocalized(@"PeerStats.NotificationsGraph")];
            [self _addGraph:stats.top_hours_graph title:TGLocalized(@"PeerStats.TopHoursGraph")];
            [self _addGraph:stats.views_by_source_graph title:TGLocalized(@"PeerStats.ViewsBySourceGraph")];
            [self _addGraph:stats.n_new_followers_by_source_graph title:TGLocalized(@"PeerStats.FollowersBySourceGraph")];
            [self _addGraph:stats.languages_graph title:TGLocalized(@"PeerStats.LanguagesGraph")];
            [self _addGraph:stats.interactions_graph title:TGLocalized(@"PeerStats.InteractionsGraph")];
            [self _addGraph:stats.iv_interactions_graph title:TGLocalized(@"PeerStats.IVInteractionsGraph")];
            [self _addGraph:stats.reactions_by_emotion_graph title:TGLocalized(@"PeerStats.ReactionsGraph")];
            [self _addGraph:stats.story_interactions_graph title:TGLocalized(@"PeerStats.StoryInteractionsGraph")];
            [self _addGraph:stats.story_reactions_by_emotion_graph title:TGLocalized(@"PeerStats.StoryReactionsGraph")];
            [self _addRecentPosts:stats.recent_posts_interactions];
        }
        else if ([_stats isKindOfClass:[TLstats_MegagroupStats class]])
        {
            TLstats_MegagroupStats *stats = (TLstats_MegagroupStats *)_stats;
            [self _addGraph:stats.growth_graph title:TGLocalized(@"PeerStats.GrowthGraph")];
            [self _addGraph:stats.members_graph title:TGLocalized(@"PeerStats.MembersGraph")];
            [self _addGraph:stats.n_new_members_by_source_graph title:TGLocalized(@"PeerStats.MembersBySourceGraph")];
            [self _addGraph:stats.languages_graph title:TGLocalized(@"PeerStats.LanguagesGraph")];
            [self _addGraph:stats.messages_graph title:TGLocalized(@"PeerStats.MessagesGraph")];
            [self _addGraph:stats.actions_graph title:TGLocalized(@"PeerStats.ActionsGraph")];
            [self _addGraph:stats.top_hours_graph title:TGLocalized(@"PeerStats.TopHoursGraph")];
            [self _addGraph:stats.weekdays_graph title:TGLocalized(@"PeerStats.WeekdaysGraph")];
            [self _addTopUsers:stats];
        }
    }
    else
    {
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:@[
            [[TGCommentCollectionItem alloc] initWithFormattedText:_errorText]
        ]];
        section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
        [self.menuSections addSection:section];
    }
    
    [self.collectionView reloadData];
}

- (void)_addRecentPosts:(NSArray *)posts
{
    NSMutableArray *items = [[NSMutableArray alloc] init];
    for (id postObject in posts)
    {
        if (![postObject isKindOfClass:[TLPostInteractionCounters$postInteractionCountersMessage class]])
            continue;
        
        TLPostInteractionCounters$postInteractionCountersMessage *counters = (TLPostInteractionCounters$postInteractionCountersMessage *)postObject;
        int messageId = counters.msg_id;
        TGMessage *message = [TGDatabaseInstance() loadMessageWithMid:messageId peerId:_conversation.conversationId];
        NSString *title = [message.text stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
        if (title.length == 0)
            title = [NSString stringWithFormat:TGLocalized(@"PeerStats.MessageNumber"), messageId];
        
        NSString *value = [NSString stringWithFormat:TGLocalized(@"PeerStats.PostCounters"), [TGStatsGraph valueString:(double)counters.views], [TGStatsGraph valueString:(double)counters.forwards]];
        
        __weak TGPeerStatsController *weakSelf = self;
        TGBlockVariantCollectionItem *item = [[TGBlockVariantCollectionItem alloc] initWithTitle:title variant:value selected:^
        {
            __strong TGPeerStatsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                TGMessageStatsController *controller = [[TGMessageStatsController alloc] initWithConversation:strongSelf->_conversation messageId:messageId datacenterId:strongSelf->_datacenterId];
                [strongSelf.navigationController pushViewController:controller animated:true];
            }
        }];
        item.flexibleLayout = true;
        [items addObject:item];
    }
    
    if (items.count != 0)
    {
        [items insertObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerStats.RecentPosts")] atIndex:0];
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:items];
        section.insets = UIEdgeInsetsMake(22.0f, 0.0f, 32.0f, 0.0f);
        [self.menuSections addSection:section];
    }
}

- (void)_addUsersSection:(NSString *)title entries:(NSArray *)entries subtitle:(NSString *(^)(id))subtitle userId:(int64_t (^)(id))userId
{
    NSMutableArray *items = [[NSMutableArray alloc] init];
    for (id entry in entries)
    {
        int64_t uid = userId(entry);
        TGUser *user = [TGDatabaseInstance() loadUser:uid];
        if (user != nil)
        {
            int64_t userUid = user.uid;
            NSString *subtitleText = subtitle(entry);
            TGUserSubtitleCollectionItem *item = [[TGUserSubtitleCollectionItem alloc] initWithUser:user subtitle:subtitleText selected:^
            {
                [[TGInterfaceManager instance] navigateToProfileOfUser:userUid];
            }];
            [items addObject:item];
        }
    }
    
    if (items.count != 0)
    {
        [items insertObject:[[TGHeaderCollectionItem alloc] initWithTitle:title] atIndex:0];
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:items];
        section.insets = UIEdgeInsetsMake(22.0f, 0.0f, 0.0f, 0.0f);
        [self.menuSections addSection:section];
    }
}

- (void)_addTopUsers:(TLstats_MegagroupStats *)stats
{
    [self _addUsersSection:TGLocalized(@"PeerStats.TopPosters") entries:stats.top_posters subtitle:^NSString *(TLStatsGroupTopPoster *entry)
    {
        NSString *result = [effectiveLocalization() getPluralized:@"PeerStats.MessagesCount" count:entry.messages];
        if (entry.avg_chars >= 1)
        {
            NSString *average = [effectiveLocalization() getPluralized:@"PeerStats.AverageChars" count:entry.avg_chars];
            result = [NSString stringWithFormat:@"%@, %@", result, average];
        }
        return result;
    } userId:^int64_t(TLStatsGroupTopPoster *entry)
    {
        return entry.user_id;
    }];
    
    [self _addUsersSection:TGLocalized(@"PeerStats.TopAdmins") entries:stats.top_admins subtitle:^NSString *(TLStatsGroupTopAdmin *entry)
    {
        return [NSString stringWithFormat:TGLocalized(@"PeerStats.AdminActions"), entry.deleted, entry.kicked, entry.banned];
    } userId:^int64_t(TLStatsGroupTopAdmin *entry)
    {
        return entry.user_id;
    }];
    
    [self _addUsersSection:TGLocalized(@"PeerStats.TopInviters") entries:stats.top_inviters subtitle:^NSString *(TLStatsGroupTopInviter *entry)
    {
        return [effectiveLocalization() getPluralized:@"PeerStats.InvitationsCount" count:entry.invitations];
    } userId:^int64_t(TLStatsGroupTopInviter *entry)
    {
        return entry.user_id;
    }];
}

@end
