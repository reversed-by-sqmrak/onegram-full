#import "TGMessageStatsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDateUtils.h"

#import "TL/TLMetaScheme.h"

#import "TGButtonCollectionItem.h"
#import "TGCommentCollectionItem.h"
#import "TGConversation+Telegraph.h"
#import "TGConversationCollectionItem.h"
#import "TGDatabase.h"
#import "TGHeaderCollectionItem.h"
#import "TGMessage+Telegraph.h"
#import "TGInterfaceManager.h"
#import "TGPresentation.h"
#import "TGStatsGraph.h"
#import "TGStatsGraphCollectionItem.h"
#import "TGStatsSignals.h"
#import "TGVariantCollectionItem.h"

@interface TGConversationCollectionItem (TGMessageStats)
@property (nonatomic, strong) NSString *status;
@end

@interface TGMessageStatsController ()
{
    TGConversation *_conversation;
    int _messageId;
    int _datacenterId;
    TLstats_MessageStats *_stats;
    bool _statsLoaded;
    NSMutableArray *_forwards;
    int _forwardsCount;
    NSString *_nextOffset;
    bool _loadingForwards;
    SMetaDisposable *_statsDisposable;
    SMetaDisposable *_forwardsDisposable;
    SDisposableSet *_graphDisposables;
    TGActivityIndicatorView *_activityIndicator;
    TGButtonCollectionItem *_loadMoreItem;
}

@end

@implementation TGMessageStatsController

- (instancetype)initWithConversation:(TGConversation *)conversation messageId:(int)messageId datacenterId:(int)datacenterId
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _messageId = messageId;
        _datacenterId = datacenterId;
        _forwards = [[NSMutableArray alloc] init];
        _statsDisposable = [[SMetaDisposable alloc] init];
        _forwardsDisposable = [[SMetaDisposable alloc] init];
        _graphDisposables = [[SDisposableSet alloc] init];
        
        self.title = TGLocalized(@"MessageStats.Title");
        
        _loadMoreItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"MessageStats.LoadMore") action:@selector(loadMorePressed)];
        _loadMoreItem.deselectAutomatically = true;
        
        __weak TGMessageStatsController *weakSelf = self;
        bool dark = [TGPresentation current].pallete.isDark;
        SSignal *statsSignal = [[TGStatsSignals messageStatsForPeerId:conversation.conversationId accessHash:conversation.accessHash messageId:messageId datacenterId:datacenterId dark:dark] deliverOn:[SQueue mainQueue]];
        [_statsDisposable setDisposable:[statsSignal startWithNext:^(TLstats_MessageStats *stats)
        {
            __strong TGMessageStatsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_stats = stats;
                strongSelf->_statsLoaded = true;
                [strongSelf _rebuild];
            }
        } error:^(id error)
        {
            __strong TGMessageStatsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_statsLoaded = true;
                [strongSelf _rebuild];
            }
        } completed:nil]];
        
        [self _loadForwards];
    }
    return self;
}

- (void)dealloc
{
    [_statsDisposable dispose];
    [_forwardsDisposable dispose];
    [_graphDisposables dispose];
}

- (void)loadView
{
    [super loadView];
    
    if (!_statsLoaded)
    {
        _activityIndicator = [[TGActivityIndicatorView alloc] initWithActivityIndicatorStyle:2];
        _activityIndicator.color = self.presentation.pallete.collectionMenuSpinnerColor;
        _activityIndicator.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        _activityIndicator.frame = CGRectMake(floorf((self.view.bounds.size.width - _activityIndicator.frame.size.width) * 0.5f), floorf((self.view.bounds.size.height - _activityIndicator.frame.size.height) * 0.5f), _activityIndicator.frame.size.width, _activityIndicator.frame.size.height);
        [_activityIndicator startAnimating];
        [self.view addSubview:_activityIndicator];
    }
}

- (void)_loadForwards
{
    if (!_loadingForwards)
    {
        _loadingForwards = true;
        
        __weak TGMessageStatsController *weakSelf = self;
        SSignal *signal = [[TGStatsSignals publicForwardsForPeerId:_conversation.conversationId accessHash:_conversation.accessHash messageId:_messageId offset:_nextOffset datacenterId:_datacenterId] deliverOn:[SQueue mainQueue]];
        [_forwardsDisposable setDisposable:[signal startWithNext:^(TLstats_PublicForwards *result)
        {
            __strong TGMessageStatsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_loadingForwards = false;
                [strongSelf _appendForwards:result];
            }
        } error:^(id error)
        {
            __strong TGMessageStatsController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_loadingForwards = false;
                strongSelf->_nextOffset = nil;
                if (strongSelf->_statsLoaded)
                    [strongSelf _rebuild];
            }
        } completed:nil]];
    }
}

- (void)_appendForwards:(TLstats_PublicForwards *)result
{
    NSMutableDictionary *chats = [[NSMutableDictionary alloc] init];
    for (id chat in result.chats)
    {
        TGConversation *conversation = [[TGConversation alloc] initWithTelegraphChatDesc:chat];
        if (conversation.conversationId != 0)
            chats[@(conversation.conversationId)] = conversation;
    }
    
    for (id forward in result.forwards)
    {
        if (![forward isKindOfClass:[TLPublicForward$publicForwardMessage class]])
            continue;
        
        TLMessage *messageDesc = ((TLPublicForward$publicForwardMessage *)forward).message;
        TGMessage *message = [[TGMessage alloc] initWithTelegraphMessageDesc:messageDesc];
        TGConversation *conversation = chats[@(message.cid)];
        if (message.mid != 0 && conversation != nil)
        {
            int views = message.viewCount.viewCount;
            [_forwards addObject:@{
                @"conversation": conversation,
                @"mid": @(message.mid),
                @"views": @(views)
            }];
        }
    }
    
    int count = (int)result.count;
    if (count < (int)_forwards.count)
        count = (int)_forwards.count;
    _forwardsCount = count;
    
    NSString *nextOffset = result.next_offset;
    if (nextOffset.length != 0 && result.forwards.count != 0)
        _nextOffset = nextOffset;
    else
        _nextOffset = nil;
    
    if (_statsLoaded)
        [self _rebuild];
}

- (void)loadMorePressed
{
    if (_nextOffset != nil)
        [self _loadForwards];
}

- (TGCollectionItem *)_valueItem:(NSString *)title value:(NSString *)value
{
    TGVariantCollectionItem *item = [[TGVariantCollectionItem alloc] initWithTitle:title variant:value action:NULL];
    item.selectable = false;
    item.hideArrow = true;
    return item;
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
    
    __weak TGMessageStatsController *weakSelf = self;
    __weak TGStatsGraphCollectionItem *weakGraphItem = graphItem;
    SSignal *signal = [[TGStatsSignals graph:graph peerId:_conversation.conversationId datacenterId:_datacenterId] deliverOn:[SQueue mainQueue]];
    [_graphDisposables add:[signal startWithNext:^(TGStatsGraph *result)
    {
        __strong TGMessageStatsController *strongSelf = weakSelf;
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
    
    NSMutableArray *overviewItems = [[NSMutableArray alloc] init];
    [overviewItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PeerStats.Overview")]];
    TGMessage *message = [TGDatabaseInstance() loadMessageWithMid:_messageId peerId:_conversation.conversationId];
    TGMessageViewCountContentProperty *viewCount = message.viewCount;
    if (viewCount != nil)
        [overviewItems addObject:[self _valueItem:TGLocalized(@"MessageStats.Views") value:[TGStatsGraph valueString:(double)viewCount.viewCount]]];
    [overviewItems addObject:[self _valueItem:TGLocalized(@"MessageStats.PublicShares") value:[TGStatsGraph valueString:(double)_forwardsCount]]];
    TGCollectionMenuSection *overviewSection = [[TGCollectionMenuSection alloc] initWithItems:overviewItems];
    overviewSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
    [self.menuSections addSection:overviewSection];
    
    [_graphDisposables dispose];
    _graphDisposables = [[SDisposableSet alloc] init];
    if (_stats != nil)
    {
        [self _addGraph:_stats.views_graph title:TGLocalized(@"MessageStats.ViewsGraph")];
        [self _addGraph:_stats.reactions_by_emotion_graph title:TGLocalized(@"PeerStats.ReactionsGraph")];
    }
    
    if (_forwards.count != 0)
    {
        NSMutableArray *items = [[NSMutableArray alloc] init];
        [items addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"MessageStats.PublicSharesHeader")]];
        for (NSDictionary *forward in _forwards)
        {
            TGConversation *conversation = forward[@"conversation"];
            int mid = [forward[@"mid"] intValue];
            int views = [forward[@"views"] intValue];
            TGConversationCollectionItem *item = [[TGConversationCollectionItem alloc] initWithConversation:conversation];
            item.status = [effectiveLocalization() getPluralized:@"MessageStats.ViewsCount" count:views];
            __weak TGMessageStatsController *weakSelf = self;
            item.selected = ^(TGConversation *selectedConversation)
            {
                __strong TGMessageStatsController *strongSelf = weakSelf;
                if (strongSelf != nil)
                {
                    [[TGInterfaceManager instance] navigateToConversationWithId:selectedConversation.conversationId conversation:selectedConversation performActions:false atMessage:@{@"mid": @(mid)} clearStack:false openKeyboard:false canOpenKeyboardWhileInTransition:false navigationController:(TGNavigationController *)strongSelf.navigationController animated:true];
                }
            };
            [items addObject:item];
        }
        if (_nextOffset != nil)
            [items addObject:_loadMoreItem];
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:items];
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
