#import "TGVoiceChatController.h"

#import <float.h>
#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../OnegramRuntime/OGDeviceTier.h"
#import "TGDatabase.h"
#import "TGChannelBannedRights+Telegraph.h"
#import "TGChannelManagementSignals.h"
#import "TGGroupCallSession.h"
#import "TGGroupCallSessionState.h"
#import "TGGroupCallParticipantsState.h"
#import "TGGroupCallParticipant.h"
#import "TGGroupCallInfo.h"
#import "TGGroupCallSignals.h"
#import "TGInterfaceManager.h"
#import "TGPresentation.h"
#import "TGShareMenu.h"
#import "TGSendMessageSignals.h"
#import "TGLegacyComponentsContext.h"
#import "TGCustomAlertView.h"
#import "TGVoiceChatActionButton.h"
#import "TGVoiceChatAnimationView.h"
#import "TGVoiceChatControllerView.h"
#import "TGVoiceChatInviteCell.h"
#import "TGVoiceChatParticipantCell.h"
#import "TGVoiceChatParticipantItem.h"
#import "TGVoiceChatPassthroughView.h"
#import "TGVoiceChatSideButton.h"
#import "TGVoiceChatTableView.h"

@interface TGVoiceChatController () {
    TGGroupCallSessionState *_state;
    NSArray *_items;
    NSMutableDictionary *_peerCache;
    NSMutableSet *_invitedPeerIds;
    NSDictionary *_audioLevels;
    UIColor *_normalButtonColor;
    UIColor *_activeButtonColor;
    bool _pushingToTalk;
    NSTimer *_pressTimer;
    double _pressTimestamp;
    bool _appeared;
    bool _animatingOut;
    bool _hadState;
    bool _wasRaisedHand;
    bool _wasCanUnmute;
    NSArray *_joinAsPeerIds;
    UIView *_dimView;
    UIView *_contentView;
    UIView *_backgroundView;
    UIImageView *_topPanelView;
    UILabel *_titleLabel;
    UILabel *_subtitleLabel;
    UIButton *_optionsButton;
    UIButton *_closeButton;
    TGVoiceChatTableView *_tableView;
    UIImageView *_listTopCornersView;
    UIImageView *_listBottomCornersView;
    UIImageView *_bottomGradientView;
    UIView *_bottomPanelView;
    TGVoiceChatSideButton *_audioButton;
    TGVoiceChatSideButton *_leaveButton;
    TGVoiceChatActionButton *_actionButton;
    UIView *_toastView;
    float _listInitialInset;
    float _layoutTopInset;
    float _listTopY;
    SMetaDisposable *_stateDisposable;
    SMetaDisposable *_levelsDisposable;
    SMetaDisposable *_actionDisposable;
    SMetaDisposable *_joinAsDisposable;
    TGGroupCallSession *_session;
}

@end

static UIImage *TGVoiceChatCornerImage(int type, UIColor *color)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(25.0f, 12.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(context, color.CGColor);
    CGContextFillRect(context, CGRectMake(0.0f, 0.0f, 25.0f, 12.0f));
    CGContextSetBlendMode(context, kCGBlendModeClear);
    CGContextFillRect(context, CGRectMake(12.0f, 1.0f, 25.0f, 12.0f));
    CGFloat ellipseY = type == 0 ? -12.0f : 0.0f;
    CGContextFillEllipseInRect(context, CGRectMake(0.0f, ellipseY, 24.0f, 24.0f));
    CGContextFillEllipseInRect(context, CGRectMake(1.0f, ellipseY, 24.0f, 24.0f));
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [image stretchableImageWithLeftCapWidth:12 topCapHeight:0];
}

static UIImage *TGVoiceChatTopPanelImage(UIColor *color)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(25.0f, 25.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(context, color.CGColor);
    CGContextFillEllipseInRect(context, CGRectMake(0.0f, 0.0f, 24.0f, 24.0f));
    CGContextFillEllipseInRect(context, CGRectMake(1.0f, 0.0f, 24.0f, 24.0f));
    CGContextFillRect(context, CGRectMake(12.0f, 0.0f, 1.0f, 12.0f));
    CGContextFillRect(context, CGRectMake(0.0f, 12.0f, 25.0f, 13.0f));
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [image stretchableImageWithLeftCapWidth:12 topCapHeight:12];
}

static UIImage *TGVoiceChatBottomGradientImage(UIColor *color)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(1.0f, 70.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[(__bridge id)[color colorWithAlphaComponent:0.0f].CGColor, (__bridge id)color.CGColor];
    CGFloat locations[2] = {0.0f, 1.0f};
    CGGradientRef gradient = CGGradientCreateWithColors(colorSpace, (__bridge CFArrayRef)colors, locations);
    CGContextDrawLinearGradient(context, gradient, CGPointMake(0.0f, 0.0f), CGPointMake(0.0f, 70.0f), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(colorSpace);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [image stretchableImageWithLeftCapWidth:0 topCapHeight:0];
}

static UIImage *TGVoiceChatMoreButtonImage(int type)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28.0f, 28.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat pixel = TGScreenPixel;
    CGContextSetFillColorWithColor(context, [UIColor colorWithRed:0.172549f green:0.172549f blue:0.180392f alpha:1.0f].CGColor);
    CGContextFillEllipseInRect(context, CGRectMake(0.0f, 0.0f, 28.0f, 28.0f));
    CGContextSetFillColorWithColor(context, [UIColor whiteColor].CGColor);
    CGContextSetStrokeColorWithColor(context, [UIColor whiteColor].CGColor);
    if (type == 1)
    {
        CGContextSetLineWidth(context, 2.0f);
        CGContextSetLineCap(context, kCGLineCapRound);
        CGContextSetLineJoin(context, kCGLineJoinRound);
        CGContextMoveToPoint(context, pixel + 7.0f, pixel + 11.0f);
        CGContextAddLineToPoint(context, 14.0f, 17.0f);
        CGContextAddLineToPoint(context, 21.0f - pixel, pixel + 11.0f);
        CGContextStrokePath(context);
    }
    else
    {
        for (int i = 0; i < 3; i++)
        {
            CGFloat x = 7.0f + (CGFloat)i * 5.5f;
            CGContextFillEllipseInRect(context, CGRectMake(x, 14.0f, 3.5f, 3.5f));
        }
    }
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

@implementation TGVoiceChatController

- (instancetype)initWithSession:(TGGroupCallSession *)session
{
    self = [super init];
    if (self != nil)
    {
        _session = session;
        _peerCache = [[NSMutableDictionary alloc] init];
        _invitedPeerIds = [[NSMutableSet alloc] init];
        _items = @[];
        _stateDisposable = [[SMetaDisposable alloc] init];
        _levelsDisposable = [[SMetaDisposable alloc] init];
        _actionDisposable = [[SMetaDisposable alloc] init];
        _joinAsDisposable = [[SMetaDisposable alloc] init];
        self.isImportant = true;
    }
    return self;
}

- (void)dealloc
{
    [_stateDisposable dispose];
    [_levelsDisposable dispose];
    [_actionDisposable dispose];
    [_joinAsDisposable dispose];
    [_pressTimer invalidate];
    _tableView.delegate = nil;
    _tableView.dataSource = nil;
}

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return UIStatusBarStyleLightContent;
}

- (BOOL)shouldAutorotate
{
    return NO;
}

- (void)loadView
{
    TGVoiceChatControllerView *rootView = [[TGVoiceChatControllerView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    rootView.backgroundColor = [UIColor clearColor];
    __weak TGVoiceChatController *weakSelf = self;
    rootView.layoutBlock = ^{
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf layoutViews];
    };
    self.view = rootView;

    _dimView = [[UIView alloc] init];
    _dimView.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.5f];
    UITapGestureRecognizer *tapRecognizer = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dimTapped)];
    [_dimView addGestureRecognizer:tapRecognizer];
    [rootView addSubview:_dimView];

    _contentView = [[TGVoiceChatPassthroughView alloc] init];
    [rootView addSubview:_contentView];

    UIColor *panelColor = [UIColor colorWithRed:0.109804f green:0.109804f blue:0.117647f alpha:1.0f];
    _backgroundView = [[UIView alloc] init];
    _backgroundView.backgroundColor = panelColor;
    _backgroundView.userInteractionEnabled = false;
    [_contentView addSubview:_backgroundView];

    _tableView = [[TGVoiceChatTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _tableView.backgroundColor = [UIColor clearColor];
    _tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    _tableView.showsVerticalScrollIndicator = false;
    _tableView.delegate = self;
    _tableView.dataSource = self;
    _tableView.rowHeight = 56.0f;
    if ([_tableView respondsToSelector:@selector(setBackgroundView:)])
        _tableView.backgroundView = nil;
    [_contentView addSubview:_tableView];

    _listBottomCornersView = [[UIImageView alloc] initWithImage:TGVoiceChatCornerImage(0, panelColor)];
    _listBottomCornersView.userInteractionEnabled = false;
    [_tableView addSubview:_listBottomCornersView];

    _listTopCornersView = [[UIImageView alloc] initWithImage:TGVoiceChatCornerImage(1, panelColor)];
    _listTopCornersView.userInteractionEnabled = false;
    [_contentView addSubview:_listTopCornersView];

    _topPanelView = [[UIImageView alloc] initWithImage:TGVoiceChatTopPanelImage(panelColor)];
    _topPanelView.userInteractionEnabled = false;
    [_contentView addSubview:_topPanelView];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.backgroundColor = [UIColor clearColor];
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.font = TGMediumSystemFontOfSize(17.0f);
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    [_topPanelView addSubview:_titleLabel];

    _subtitleLabel = [[UILabel alloc] init];
    _subtitleLabel.backgroundColor = [UIColor clearColor];
    _subtitleLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.5f];
    _subtitleLabel.font = TGSystemFontOfSize(13.0f);
    _subtitleLabel.textAlignment = NSTextAlignmentCenter;
    [_topPanelView addSubview:_subtitleLabel];

    _optionsButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_optionsButton setImage:TGVoiceChatMoreButtonImage(0) forState:UIControlStateNormal];
    [_optionsButton addTarget:self action:@selector(optionsPressed) forControlEvents:UIControlEventTouchUpInside];
    [_topPanelView addSubview:_optionsButton];

    _closeButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_closeButton setImage:TGVoiceChatMoreButtonImage(1) forState:UIControlStateNormal];
    [_closeButton addTarget:self action:@selector(closePressed) forControlEvents:UIControlEventTouchUpInside];
    [_topPanelView addSubview:_closeButton];

    _bottomGradientView = [[UIImageView alloc] initWithImage:TGVoiceChatBottomGradientImage(panelColor)];
    _bottomGradientView.userInteractionEnabled = false;
    [_contentView addSubview:_bottomGradientView];

    _bottomPanelView = [[UIView alloc] init];
    _bottomPanelView.backgroundColor = panelColor;
    [_contentView addSubview:_bottomPanelView];

    _audioButton = [[TGVoiceChatSideButton alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 56.0f, 56.0f)];
    [_audioButton addTarget:self action:@selector(audioPressed) forControlEvents:UIControlEventTouchUpInside];
    [_bottomPanelView addSubview:_audioButton];

    _leaveButton = [[TGVoiceChatSideButton alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 56.0f, 56.0f)];
    UIColor *leaveColor = [[UIColor colorWithRed:1.0f green:0.231373f blue:0.188235f alpha:1.0f] colorWithAlphaComponent:0.3f];
    [_leaveButton setFillColor:leaveColor icon:2 text:TGLocalized(@"VoiceChat.Leave") animated:false];
    [_leaveButton addTarget:self action:@selector(leavePressed) forControlEvents:UIControlEventTouchUpInside];
    [_bottomPanelView addSubview:_leaveButton];

    _actionButton = [[TGVoiceChatActionButton alloc] init];
    _actionButton.colorsUpdated = ^(UIColor *normalColor, UIColor *activeColor) {
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_normalButtonColor = normalColor;
            strongSelf->_activeButtonColor = activeColor;
            [strongSelf updateButtonsAnimated:true];
        }
    };
    UILongPressGestureRecognizer *pressGesture = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(actionButtonPress:)];
    pressGesture.minimumPressDuration = 0.001;
    [_actionButton addGestureRecognizer:pressGesture];
    [_contentView addSubview:_actionButton];

    [_actionButton setState:0 title:TGLocalized(@"VoiceChat.Connecting") subtitle:nil animated:false];
    [self updateButtonsAnimated:false];

    [_stateDisposable setDisposable:[[[_session state] deliverOn:[SQueue mainQueue]] startWithNext:^(TGGroupCallSessionState *state) {
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf applyState:state];
    }]];

    [_levelsDisposable setDisposable:[[[_session audioLevels] deliverOn:[SQueue mainQueue]] startWithNext:^(NSDictionary *levels) {
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf applyAudioLevels:levels];
    }]];

    [_joinAsDisposable setDisposable:[[[TGGroupCallSignals joinAsPeerIdsForPeerId:_session.peerId] deliverOn:[SQueue mainQueue]] startWithNext:^(NSArray *peerIds) {
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
            strongSelf->_joinAsPeerIds = peerIds;
    }]];
}

- (float)contentWidthForSize:(CGSize)size
{
    if (TGIsPad())
        return MIN(size.width, 375.0f);
    return (float)size.width;
}

- (void)layoutViews
{
    CGRect bounds = self.view.bounds;
    UIEdgeInsets safeInset = [TGViewController safeAreaInsetForOrientation:UIInterfaceOrientationPortrait];
    CGFloat bottomInset = safeInset.bottom + 206.0f;

    _layoutTopInset = (float)MAX(safeInset.top, 20.0f);
    _listTopY = _layoutTopInset + 63.0f;

    CGFloat contentWidth = [self contentWidthForSize:bounds.size];
    CGFloat left = floorf((bounds.size.width - contentWidth) * 0.5f);

    _dimView.frame = bounds;
    _contentView.bounds = bounds;
    _contentView.center = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));

    CGFloat contentHeight = bounds.size.height - bottomInset;
    CGFloat tableHeight = contentHeight - _layoutTopInset;
    _listInitialInset = (float)MAX(tableHeight - 58.0f + 12.0f, 0.0f);

    _tableView.frame = CGRectMake(left + 14.0f, _layoutTopInset, contentWidth - 28.0f, tableHeight);
    CGFloat topInset = _listInitialInset + 63.0f;
    _tableView.contentInset = UIEdgeInsetsMake(topInset, 0.0f, 35.0f, 0.0f);
    if (_tableView.contentOffset.y <= 1.0f - _tableView.contentInset.top)
        _tableView.contentOffset = CGPointMake(0.0f, -_tableView.contentInset.top);

    _bottomGradientView.frame = CGRectMake(0.0f, contentHeight, bounds.size.width, bottomInset + 200.0f);
    _listBottomCornersView.frame = CGRectMake(left, contentHeight - 70.0f, contentWidth, 70.0f);

    CGFloat panelWidth = contentWidth - 112.0f;
    CGFloat panelInset = MAX((panelWidth - 56.0f) * 0.5f, 16.0f);
    _bottomPanelView.frame = CGRectMake(left + panelInset, 75.0f, 56.0f, 56.0f);
    _audioButton.frame = CGRectMake(left + contentWidth - panelInset - 56.0f, 75.0f, 56.0f, 56.0f);
    _leaveButton.frame = CGRectMake(left + panelInset, 75.0f, 56.0f, 56.0f);

    CGFloat actionSide = MIN(contentWidth, bounds.size.height) - 14.0f * 2.0f;
    _actionButton.frame = CGRectMake(left + floorf((contentWidth - actionSide) * 0.5f), contentHeight - actionSide - 3.0f, actionSide, actionSide);

    [self layoutDecorations];
}

- (void)layoutDecorations
{
    CGRect bounds = self.view.bounds;
    CGFloat contentWidth = [self contentWidthForSize:bounds.size];
    CGFloat left = floorf((bounds.size.width - contentWidth) * 0.5f);
    CGFloat contentHeight = bounds.size.height - (206.0f + MAX([TGViewController safeAreaInsetForOrientation:UIInterfaceOrientationPortrait].bottom, 0.0f));

    CGFloat scrollOffset = _tableView.contentOffset.y;
    CGFloat top = MAX(_layoutTopInset, _tableView.frame.origin.y - scrollOffset - 63.0f);

    _topPanelView.frame = CGRectMake(left, top, contentWidth, 75.0f);
    _backgroundView.frame = CGRectMake(left, top + 63.0f, contentWidth, MAX(contentHeight - top - 63.0f, 0.0f));
    _listTopCornersView.frame = CGRectMake(left + 14.0f, top + 63.0f, contentWidth - 28.0f, 12.0f);
    _listBottomCornersView.frame = CGRectMake(0.0f, _tableView.contentSize.height - 12.0f, _tableView.bounds.size.width, 12.0f);
    [_tableView bringSubviewToFront:_listBottomCornersView];

    _titleLabel.frame = CGRectMake(70.0f, 10.0f, contentWidth - 140.0f, 22.0f);
    [self layoutTitle];
    _optionsButton.frame = CGRectMake(12.0f, 10.0f, 44.0f, 44.0f);
    _closeButton.frame = CGRectMake(contentWidth - 56.0f, 10.0f, 44.0f, 44.0f);
}

- (void)layoutTitle
{
    CGFloat maxWidth = _topPanelView.bounds.size.width - 140.0f;
    CGSize titleSize = [_titleLabel sizeThatFits:CGSizeMake(maxWidth, FLT_MAX)];
    CGSize subtitleSize = [_subtitleLabel sizeThatFits:CGSizeMake(maxWidth, FLT_MAX)];
    CGFloat titleHeight = ceilf((float)titleSize.height);
    CGFloat subtitleHeight = 0.0f;
    if (_subtitleLabel.text.length != 0)
        subtitleHeight = ceilf((float)subtitleSize.height);
    CGFloat top = floorf((22.0f - (titleHeight + subtitleHeight)) * 0.5f) + 10.0f;
    _titleLabel.frame = CGRectMake(70.0f, top, maxWidth, titleHeight);
    _subtitleLabel.frame = CGRectMake(70.0f, top + titleHeight, maxWidth, subtitleHeight);
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView
{
    (void)scrollView;
    [self layoutDecorations];
}

- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate
{
    (void)decelerate;
    if (scrollView.contentOffset.y < scrollView.contentInset.top - 80.0f)
        [self minimize];
}

- (void)presentController
{
    if (!_appeared || self.overlayWindow.hidden)
    {
        _appeared = true;
        self.overlayWindow.hidden = false;
        [self.view setNeedsLayout];
        [self.view layoutIfNeeded];
        _animatingOut = false;
        self.view.userInteractionEnabled = true;

        _dimView.alpha = 0.0f;
        _contentView.transform = CGAffineTransformMakeTranslation(0.0f, self.view.bounds.size.height);

        __weak TGVoiceChatController *weakSelf = self;
        [UIView animateWithDuration:0.4 delay:0.0 options:(UIViewAnimationOptions)458752 animations:^{
            TGVoiceChatController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf->_dimView.alpha = 1.0f;
                strongSelf->_contentView.transform = CGAffineTransformIdentity;
            }
        } completion:nil];
    }
}

- (void)minimize
{
    [self animateOutWithCompletion:nil];
}

- (void)animateOutWithCompletion:(void (^)(void))completion
{
    if (_animatingOut || self.overlayWindow.hidden)
    {
        if (completion != nil)
            completion();
        return;
    }

    _animatingOut = true;
    self.view.userInteractionEnabled = false;

    CGFloat viewHeight = self.view.bounds.size.height;
    CGFloat offset = _topPanelView.frame.origin.y;
    CGFloat translation = viewHeight - offset;

    __weak TGVoiceChatController *weakSelf = self;
    [UIView animateWithDuration:0.3 delay:0.0 options:0 animations:^{
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_dimView.alpha = 0.0f;
            strongSelf->_contentView.transform = CGAffineTransformMakeTranslation(0.0f, translation);
        }
    } completion:^(BOOL finished) {
        (void)finished;
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf.overlayWindow.hidden = true;
            strongSelf->_contentView.transform = CGAffineTransformIdentity;
            strongSelf.view.userInteractionEnabled = true;
            strongSelf->_animatingOut = false;
        }
        if (completion != nil)
            completion();
    }];
}

- (void)dismissWithLeave
{
    __weak TGVoiceChatController *weakSelf = self;
    [self animateOutWithCompletion:^{
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf dismiss];
    }];
}

- (void)dimTapped
{
    [self minimize];
}

- (void)closePressed
{
    [self minimize];
}

- (NSDictionary *)peerInfoForPeerId:(int64_t)peerId
{
    NSNumber *key = @(peerId);
    NSDictionary *info = _peerCache[key];
    if (info != nil)
        return info;

    if (TGPeerIdIsUser(peerId))
    {
        TGUser *user = [TGDatabaseInstance() loadUser:peerId];
        if (user == nil)
            return nil;
        info = @{
            @"title": user.displayName != nil ? user.displayName : @"",
            @"firstName": user.firstName != nil ? user.firstName : @"",
            @"lastName": user.lastName != nil ? user.lastName : @"",
            @"avatar": user.photoUrlSmall != nil ? user.photoUrlSmall : @"",
            @"isUser": @1
        };
    }
    else
    {
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
        if (conversation == nil)
            return nil;
        info = @{
            @"title": conversation.chatTitle != nil ? conversation.chatTitle : @"",
            @"avatar": conversation.chatPhotoSmall != nil ? conversation.chatPhotoSmall : @"",
            @"isUser": @0
        };
    }
    _peerCache[key] = info;
    return info;
}

- (NSString *)membersStringForCount:(int)count
{
    if (count < 0)
        count = 0;
    return [effectiveLocalization() getPluralized:@"VoiceChat.Panel.Members" count:count];
}

- (void)applyState:(TGGroupCallSessionState *)state
{
    TGGroupCallSessionState *previousState = _state;
    _state = state;

    NSString *title = state.info.title;
    if (title.length == 0)
        title = TGLocalized(@"VoiceChat.Title");
    [_titleLabel setText:title];

    NSString *subtitle = nil;
    if (state.isScheduled)
    {
        subtitle = state.canManageCall ? TGLocalized(@"VoiceChat.TapToEditTitle") : TGLocalized(@"VoiceChat.Scheduled");
    }
    else
    {
        int32_t totalCount = state.participants.totalCount;
        int32_t participantsCount = state.info.participantsCount;
        if (participantsCount > totalCount)
            totalCount = participantsCount;
        subtitle = [self membersStringForCount:totalCount];
    }
    [_subtitleLabel setText:subtitle];
    [self layoutTitle];

    NSString *leaveTitle = TGLocalized(@"VoiceChat.Connecting");
    int leaveState = 0;
    NSString *leaveSubtitle = @"";
    if (state.isScheduled)
    {
        if (state.canManageCall)
        {
            leaveState = 4;
            leaveTitle = TGLocalized(@"VoiceChat.StartNow");
        }
        else if (state.info.scheduleStartSubscribed)
        {
            leaveState = 6;
            leaveTitle = TGLocalized(@"VoiceChat.CancelReminder");
        }
        else
        {
            leaveState = 5;
            leaveTitle = TGLocalized(@"VoiceChat.SetReminder");
        }
    }
    else if (state.joinState == 2 && state.networkState == 1)
    {
        if (state.isMuted)
        {
            if (state.canUnmute)
            {
                leaveState = 1;
                leaveTitle = TGLocalized(@"VoiceChat.Unmute");
            }
            else
            {
                leaveState = 3;
                if (state.raisedHand)
                {
                    leaveTitle = TGLocalized(@"VoiceChat.AskedToSpeak");
                    leaveSubtitle = TGLocalized(@"VoiceChat.AskedToSpeakHelp");
                }
                else
                {
                    leaveTitle = TGLocalized(@"VoiceChat.MutedByAdmin");
                    leaveSubtitle = TGLocalized(@"VoiceChat.MutedByAdminHelp");
                }
            }
        }
        else
        {
            leaveState = 2;
            leaveTitle = TGLocalized(_pushingToTalk ? @"VoiceChat.Live" : @"VoiceChat.Mute");
        }
    }

    [_actionButton setState:leaveState title:leaveTitle subtitle:leaveSubtitle animated:_hadState];

    if (_hadState && previousState != nil && !previousState.canUnmute && state.canUnmute && previousState.raisedHand)
        [self presentToastWithText:TGLocalized(@"VoiceChat.YouCanNowSpeak")];

    _hadState = true;
    [self updateButtonsAnimated:true];
    [self updateItems];
}

- (void)presentToastWithText:(NSString *)text
{
    [_toastView removeFromSuperview];

    UIView *toastView = [[UIView alloc] init];
    toastView.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.8f];
    toastView.layer.cornerRadius = 9.0f;
    toastView.userInteractionEnabled = false;

    UILabel *label = [[UILabel alloc] init];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = [UIColor whiteColor];
    label.font = TGSystemFontOfSize(14.0f);
    label.numberOfLines = 0;
    label.text = text;

    CGFloat contentWidth = [self contentWidthForSize:self.view.bounds.size];
    CGFloat maxWidth = contentWidth - 48.0f;
    CGSize size = [label sizeThatFits:CGSizeMake(maxWidth, FLT_MAX)];
    size.width = MIN(ceilf((float)size.width), maxWidth);
    size.height = ceilf((float)size.height);
    label.frame = CGRectMake(12.0f, 12.0f, size.width, size.height);
    [toastView addSubview:label];

    CGFloat toastWidth = size.width + 48.0f;
    CGFloat toastHeight = size.height + 48.0f;
    CGFloat x = floorf((self.view.bounds.size.width - toastWidth) * 0.5f);
    CGFloat y = _bottomPanelView.frame.origin.y - 70.0f - toastHeight;
    toastView.frame = CGRectMake(x, y, toastWidth, toastHeight);
    toastView.alpha = 0.0f;
    [_contentView addSubview:toastView];
    _toastView = toastView;

    [UIView animateWithDuration:0.2 animations:^{
        toastView.alpha = 1.0f;
    }];

    __weak UIView *weakToast = toastView;
    TGDispatchAfter(3.0, dispatch_get_main_queue(), ^{
        UIView *strongToast = weakToast;
        if (strongToast != nil)
        {
            [UIView animateWithDuration:0.2 animations:^{
                strongToast.alpha = 0.0f;
            } completion:^(BOOL finished) {
                (void)finished;
                [strongToast removeFromSuperview];
            }];
        }
    });
}

- (void)updateButtonsAnimated:(bool)animated
{
    UIColor *normalColor = _normalButtonColor;
    if (normalColor == nil)
        normalColor = [UIColor colorWithRed:0.172549f green:0.172549f blue:0.180392f alpha:1.0f];
    UIColor *activeColor = _activeButtonColor;
    if (activeColor == nil)
        activeColor = [UIColor colorWithRed:0.172549f green:0.172549f blue:0.180392f alpha:1.0f];

    if (_state.isScheduled)
    {
        [_audioButton setFillColor:normalColor icon:3 text:TGLocalized(@"VoiceChat.ShareShort") animated:animated];
    }
    else
    {
        UIColor *color = _state != nil && _state.speakerEnabled ? activeColor : normalColor;
        [_audioButton setFillColor:color icon:0 text:TGLocalized(@"Call.Speaker") animated:animated];
    }
}

- (TGVoiceChatParticipantItem *)itemForParticipant:(id)participantValue state:(TGGroupCallSessionState *)state
{
    TGGroupCallParticipant *participant = (TGGroupCallParticipant *)participantValue;
    NSDictionary *info = [self peerInfoForPeerId:participant.peerId];
    TGVoiceChatParticipantItem *item = [[TGVoiceChatParticipantItem alloc] init];
    item.peerId = participant.peerId;
    item.title = info[@"title"] != nil ? info[@"title"] : @"";
    item.firstName = info[@"firstName"];
    item.lastName = info[@"lastName"];
    NSString *avatar = info[@"avatar"];
    item.avatarUrl = avatar.length != 0 ? avatar : nil;
    item.isUser = [info[@"isUser"] boolValue];

    UIColor *greenColor = [UIColor colorWithRed:0.203922f green:0.780392f blue:0.34902f alpha:1.0f];
    UIColor *grayColor = [UIColor colorWithRed:0.596078f green:0.596078f blue:0.619608f alpha:1.0f];
    UIColor *redColor = [UIColor colorWithRed:1.0f green:0.231373f blue:0.188235f alpha:1.0f];
    UIColor *accentColor = [TGPresentation current].pallete.accentColor;
    item.wavesColor = greenColor;

    bool isSelf = participant.peerId == state.myPeerId;
    bool isOther = !isSelf;
    bool muted = isSelf ? state.isMuted : participant.muted;
    bool speaking = [state.speakingPeerIds containsObject:@(participant.peerId)] && !participant.mutedByYou && !participant.isMutedByAdmin;
    bool raisedHand = isSelf ? state.raisedHand : participant.hasRaisedHand;
    bool canUnmute = isSelf ? state.canUnmute : (!participant.muted ? true : participant.canSelfUnmute);

    if (canUnmute || !(muted && raisedHand))
    {
        if (speaking)
        {
            if (isOther && (participant.volume < 10000 || participant.volume >= 10100))
                item.status = [NSString stringWithFormat:TGLocalized(@"VoiceChat.StatusSpeakingVolume"), [NSString stringWithFormat:@"%d%%", participant.volume / 100]];
            else
                item.status = TGLocalized(@"VoiceChat.StatusSpeaking");
            item.statusColor = greenColor;
            item.icon = 0;
            item.microphoneMuted = false;
            item.microphoneColor = greenColor;
            item.wavesColor = accentColor;
        }
        else
        {
            if (isOther)
            {
                if (participant.mutedByYou)
                {
                    item.status = TGLocalized(@"VoiceChat.StatusMutedForYou");
                    item.statusColor = redColor;
                }
                else
                {
                    item.status = participant.about.length != 0 ? participant.about : TGLocalized(@"VoiceChat.StatusListening");
                    item.statusColor = grayColor;
                }
                item.icon = 0;
                item.microphoneMuted = muted || participant.mutedByYou;
                if (canUnmute && !participant.mutedByYou)
                    item.microphoneColor = grayColor;
                else
                    item.microphoneColor = redColor;
                if (participant.mutedByYou)
                    item.wavesColor = redColor;
            }
            else
            {
                item.status = TGLocalized(@"VoiceChat.You");
                item.statusColor = accentColor;
                item.icon = 0;
                item.microphoneMuted = muted || participant.mutedByYou;
                if (canUnmute && !participant.mutedByYou)
                    item.microphoneColor = grayColor;
                else
                    item.microphoneColor = redColor;
            }
        }
    }
    else
    {
        if (isOther && participant.about.length != 0)
            item.status = participant.about;
        else
            item.status = TGLocalized(@"VoiceChat.StatusWantsToSpeak");
        item.statusColor = (isOther && participant.about.length != 0) ? grayColor : accentColor;
        item.icon = 1;
        item.wavesColor = accentColor;
    }

    return item;
}

- (void)updateItems
{
    TGGroupCallSessionState *state = _state;
    NSArray *oldItems = _items;
    NSMutableArray *items = [[NSMutableArray alloc] init];
    NSMutableSet *newInvited = [[NSMutableSet alloc] init];

    if (!state.info.isStream)
    {
        for (TGGroupCallParticipant *participant in state.participants.participants)
        {
            if (participant.left)
                continue;
            [newInvited addObject:@(participant.peerId)];
            TGVoiceChatParticipantItem *item = [self itemForParticipant:participant state:state];
            [items addObject:item];
        }
    }

    for (NSNumber *peerId in [_invitedPeerIds allObjects])
    {
        if ([newInvited containsObject:peerId])
        {
            [_invitedPeerIds removeObject:peerId];
        }
        else
        {
            NSDictionary *info = [self peerInfoForPeerId:peerId.longLongValue];
            TGVoiceChatParticipantItem *item = [[TGVoiceChatParticipantItem alloc] init];
            item.peerId = peerId.longLongValue;
            item.title = info[@"title"] != nil ? info[@"title"] : @"";
            item.firstName = info[@"firstName"];
            item.lastName = info[@"lastName"];
            NSString *avatar = info[@"avatar"];
            item.avatarUrl = avatar.length != 0 ? avatar : nil;
            item.isUser = true;
            item.status = TGLocalized(@"VoiceChat.StatusInvited");
            item.statusColor = [UIColor colorWithRed:0.596078f green:0.596078f blue:0.619608f alpha:1.0f];
            item.icon = 2;
            item.wavesColor = [UIColor colorWithRed:0.203922f green:0.780392f blue:0.34902f alpha:1.0f];
            [items addObject:item];
        }
    }

    _items = items;

    bool sameItems = oldItems.count == _items.count;
    if (sameItems)
    {
        for (NSUInteger i = 0; i < _items.count; i++)
        {
            TGVoiceChatParticipantItem *oldItem = oldItems[i];
            TGVoiceChatParticipantItem *newItem = _items[i];
            if (oldItem.peerId != newItem.peerId)
            {
                sameItems = false;
                break;
            }
        }
    }

    if (sameItems)
    {
        for (NSIndexPath *indexPath in [_tableView indexPathsForVisibleRows])
        {
            if (indexPath.section == 1 && indexPath.row < (NSInteger)_items.count)
            {
                UITableViewCell *cell = [_tableView cellForRowAtIndexPath:indexPath];
                if ([cell isKindOfClass:[TGVoiceChatParticipantCell class]])
                {
                    TGVoiceChatParticipantCell *participantCell = (TGVoiceChatParticipantCell *)cell;
                    [participantCell setItem:_items[indexPath.row] animated:true];
                    [participantCell setShowsSeparator:indexPath.row != (NSInteger)_items.count - 1];
                }
            }
        }
    }
    else
    {
        [_tableView reloadData];
    }

    [self layoutDecorations];

    if (state.participants.hasMore && _items.count <= 29)
        [_session loadMoreParticipants];
}

- (void)applyAudioLevels:(NSDictionary *)levels
{
    _audioLevels = levels;
    NSNumber *selfLevel = levels[@(_state.myPeerId)];
    [_actionButton updateLevel:(float)[selfLevel doubleValue]];

    for (NSIndexPath *indexPath in [_tableView indexPathsForVisibleRows])
    {
        if (indexPath.section == 1 && indexPath.row < (NSInteger)_items.count)
        {
            UITableViewCell *cell = [_tableView cellForRowAtIndexPath:indexPath];
            if ([cell isKindOfClass:[TGVoiceChatParticipantCell class]])
            {
                TGVoiceChatParticipantCell *participantCell = (TGVoiceChatParticipantCell *)cell;
                NSNumber *level = levels[@(participantCell.item.peerId)];
                [participantCell updateAudioLevel:(float)[level doubleValue]];
            }
        }
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    (void)tableView;
    return 2;
}

- (bool)canInvite
{
    if (_state.isScheduled)
        return false;
    if (_state.info.isStream)
        return false;

    TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:_session.peerId];
    if (conversation.username.length != 0)
        return true;
    if (_state.canManageCall)
        return true;
    if (conversation.channelAdminRights.canInviteUsers)
        return true;
    return conversation.everybodyCanAddMembers;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    (void)tableView;
    if (section != 0)
        return (NSInteger)_items.count;
    return [self canInvite] ? 1 : 0;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    (void)tableView;
    if (indexPath.section == 0)
        return 46.0f;
    return 56.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.section != 0)
    {
        TGVoiceChatParticipantCell *cell = (TGVoiceChatParticipantCell *)[tableView dequeueReusableCellWithIdentifier:@"participant"];
        if (cell == nil)
            cell = [[TGVoiceChatParticipantCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"participant"];
        TGVoiceChatParticipantItem *item = _items[indexPath.row];
        [cell setItem:item animated:false];
        [cell setShowsSeparator:indexPath.row != (NSInteger)_items.count - 1];
        NSNumber *level = _audioLevels[@(item.peerId)];
        if (level != nil)
            [cell updateAudioLevel:(float)[level doubleValue]];
        return cell;
    }
    else
    {
        TGVoiceChatInviteCell *cell = (TGVoiceChatInviteCell *)[tableView dequeueReusableCellWithIdentifier:@"invite"];
        if (cell == nil)
            cell = [[TGVoiceChatInviteCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"invite"];
        return cell;
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:true];
    if (indexPath.section != 0)
    {
        if (indexPath.row < (NSInteger)_items.count)
        {
            TGVoiceChatParticipantItem *item = _items[indexPath.row];
            UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
            [self presentActionsForPeerId:item.peerId sourceView:cell];
        }
    }
    else
    {
        [self shareInviteLink];
    }
}

- (id)presentMenuWithTitle:(NSString *)title actions:(NSArray *)actions sourceView:(UIView *)sourceView
{
    TGMenuSheetController *menu = [[TGMenuSheetController alloc] initWithContext:[TGLegacyComponentsContext shared] dark:true];
    menu.dismissesByOutsideTap = true;
    menu.hasSwipeGesture = true;

    NSMutableArray *itemViews = [[NSMutableArray alloc] init];
    if (title.length != 0)
    {
        TGMenuSheetTitleItemView *titleItem = [[TGMenuSheetTitleItemView alloc] initWithTitle:nil subtitle:title];
        [itemViews addObject:titleItem];
    }

    for (NSArray *action in actions)
    {
        NSString *actionTitle = action[0];
        int32_t actionType = [action[1] intValue];
        void (^actionBlock)(void) = action[2];
        __weak TGMenuSheetController *weakMenu = menu;
        TGMenuSheetButtonItemView *itemView = [[TGMenuSheetButtonItemView alloc] initWithTitle:actionTitle type:(TGMenuSheetButtonType)actionType action:^{
            TGMenuSheetController *strongMenu = weakMenu;
            if (strongMenu != nil)
                [strongMenu dismissAnimated:true];
            actionBlock();
        }];
        [itemViews addObject:itemView];
    }

    __weak TGMenuSheetController *weakMenu = menu;
    TGMenuSheetButtonItemView *cancelItem = [[TGMenuSheetButtonItemView alloc] initWithTitle:TGLocalized(@"Common.Cancel") type:TGMenuSheetButtonTypeCancel action:^{
        TGMenuSheetController *strongMenu = weakMenu;
        if (strongMenu != nil)
            [strongMenu dismissAnimated:true];
    }];
    [itemViews addObject:cancelItem];
    [menu setItemViews:itemViews];

    UIView *presentingSourceView = sourceView != nil ? sourceView : self.view;
    [menu presentInViewController:self sourceView:presentingSourceView animated:true];
    return menu;
}

- (id)action:(NSString *)title type:(int)type block:(void (^)(void))block
{
    return @[title, @(type), [block copy]];
}

- (void)audioPressed
{
    if (_state.isScheduled)
        [self shareInviteLink];
    else
        [_session toggleSpeaker];
}

- (void)leavePressed
{
    if (_state.canManageCall)
    {
        NSArray *actions = @[
            [self action:TGLocalized(@"VoiceChat.EndVoiceChat") type:2 block:^{
                [self confirmEndVoiceChat];
            }],
            [self action:TGLocalized(@"VoiceChat.LeaveVoiceChat") type:0 block:^{
                [self leave];
            }]
        ];
        [self presentMenuWithTitle:nil actions:actions sourceView:_audioButton];
    }
    else
    {
        [self leave];
    }
}

- (void)leave
{
    [_session leave];
    [self dismissWithLeave];
}

- (void)confirmEndVoiceChat
{
    __weak TGVoiceChatController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"VoiceChat.EndConfirmationTitle") message:TGLocalized(@"VoiceChat.EndConfirmationText") cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"VoiceChat.EndConfirmationEnd") destructive:true completionBlock:^(bool okButtonPressed) {
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
        {
            [strongSelf->_session endForAll];
            [strongSelf dismissWithLeave];
        }
    } disableKeyboardWorkaround:false];
}

- (void)optionsPressed
{
    NSMutableArray *actions = [[NSMutableArray alloc] init];
    if (_joinAsPeerIds.count >= 2 && !_state.isScheduled)
    {
        [actions addObject:[self action:TGLocalized(@"VoiceChat.DisplayAs") type:0 block:^{
            [self presentJoinAsOptions];
        }]];
    }
    if (_state.canManageCall)
    {
        [actions addObject:[self action:TGLocalized(@"VoiceChat.EditTitle") type:0 block:^{
            [self editTitle];
        }]];
        if (_state.info.canChangeJoinMuted && !_state.isScheduled)
        {
            bool joinMuted = _state.info.joinMuted;
            NSString *title = joinMuted ? TGLocalized(@"VoiceChat.SpeakPermissionAdmin") : TGLocalized(@"VoiceChat.SpeakPermissionEveryone");
            [actions addObject:[self action:title type:0 block:^{
                [_session setJoinMuted:!joinMuted];
            }]];
        }
    }
    [actions addObject:[self action:TGLocalized(@"VoiceChat.Share") type:0 block:^{
        [self shareInviteLink];
    }]];
    if (_state.canManageCall)
    {
        [actions addObject:[self action:TGLocalized(@"VoiceChat.EndVoiceChat") type:2 block:^{
            [self confirmEndVoiceChat];
        }]];
    }
    [self presentMenuWithTitle:nil actions:actions sourceView:_optionsButton];
}

- (void)presentJoinAsOptions
{
    NSMutableArray *actions = [[NSMutableArray alloc] init];
    for (NSNumber *peerIdNumber in _joinAsPeerIds)
    {
        int64_t peerId = peerIdNumber.longLongValue;
        NSDictionary *info = [self peerInfoForPeerId:peerId];
        NSString *title = info[@"title"] != nil ? info[@"title"] : @"";
        if (peerId == _state.myPeerId)
            title = [title stringByAppendingString:@" ✓"];
        __weak TGVoiceChatController *weakSelf = self;
        [actions addObject:[self action:title type:0 block:^{
            TGVoiceChatController *strongSelf = weakSelf;
            if (strongSelf != nil && peerId != strongSelf->_state.myPeerId)
                [strongSelf->_session rejoinAsPeerId:peerId];
        }]];
    }
    [self presentMenuWithTitle:TGLocalized(@"VoiceChat.DisplayAsInfo") actions:actions sourceView:_optionsButton];
}

- (void)editTitle
{
    __weak TGVoiceChatController *weakSelf = self;
    [TGCustomAlertView presentTextInputAlertWithTitle:TGLocalized(@"VoiceChat.EditTitle") message:TGLocalized(@"VoiceChat.EditTitleText") placeholder:TGLocalized(@"VoiceChat.Title") text:_state.info.title keyboardType:UIKeyboardTypeDefault cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"Common.Done") completionBlock:^(NSString *text) {
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil && text != nil)
        {
            NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            [strongSelf->_session editTitle:trimmed];
        }
    }];
}

- (void)shareInviteLink
{
    TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:_session.peerId];
    __weak TGVoiceChatController *weakSelf = self;
    SSignal *signal = nil;
    if (conversation.username.length != 0)
    {
        NSString *link = [NSString stringWithFormat:@"https://t.me/%@?voicechat", conversation.username];
        signal = [SSignal single:link];
    }
    else
    {
        signal = [TGGroupCallSignals exportInviteLinkWithReference:_session.reference canSelfUnmute:!_state.isBroadcast];
    }

    [_actionDisposable setDisposable:[[signal deliverOn:[SQueue mainQueue]] startWithNext:^(NSString *link) {
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil && link.length != 0)
        {
            NSString *copyTitle = TGLocalized(@"VoiceChat.CopyInviteLink");
            [TGShareMenu presentInParentController:strongSelf menuController:nil buttonTitle:copyTitle buttonAction:^{
                [UIPasteboard generalPasteboard].string = link;
            } shareAction:^(NSArray *peerIds, NSString *caption) {
                [[TGShareSignals shareText:link toPeerIds:peerIds caption:caption] startWithNext:nil];
            } externalShareItemSignal:[SSignal single:[NSURL URLWithString:link]] sourceView:strongSelf.view sourceRect:nil barButtonItem:nil];
        }
    }]];
}

- (void)presentActionsForPeerId:(int64_t)peerId sourceView:(UIView *)sourceView
{
    TGGroupCallParticipant *participant = [_state.participants participantWithPeerId:peerId];
    NSMutableArray *actions = [[NSMutableArray alloc] init];
    NSDictionary *info = [self peerInfoForPeerId:peerId];

    if (peerId == _state.myPeerId)
    {
        if (_state.raisedHand)
        {
            [actions addObject:[self action:TGLocalized(@"VoiceChat.CancelSpeakRequest") type:0 block:^{
                [self->_session lowerHand];
            }]];
        }
    }
    else
    {
        NSString *openTitle = TGPeerIdIsChannel(peerId) ? TGLocalized(@"VoiceChat.OpenChannel") : TGLocalized(@"VoiceChat.OpenChat");
        [actions addObject:[self action:openTitle type:0 block:^{
            [self openChatWithPeerId:peerId];
        }]];
        if (participant != nil)
        {
            if (_state.canManageCall)
            {
                if (participant.isMutedByAdmin)
                {
                    [actions addObject:[self action:TGLocalized(@"VoiceChat.UnmutePeer") type:0 block:^{
                        [self->_session setParticipantMuted:false peerId:peerId];
                    }]];
                }
                else
                {
                    [actions addObject:[self action:TGLocalized(@"VoiceChat.MutePeer") type:0 block:^{
                        [self->_session setParticipantMuted:true peerId:peerId];
                    }]];
                }
            }
            else
            {
                BOOL mutedByYou = participant.mutedByYou;
                NSString *title = mutedByYou ? TGLocalized(@"VoiceChat.UnmuteForMe") : TGLocalized(@"VoiceChat.MuteForMe");
                [actions addObject:[self action:title type:0 block:^{
                    [self->_session setParticipantMuted:!mutedByYou peerId:peerId];
                }]];
            }

            NSArray *volumes = @[@5000, @10000, @15000, @20000];
            for (NSNumber *volumeNumber in volumes)
            {
                int32_t volume = volumeNumber.intValue;
                if (volume == participant.volume)
                    continue;
                NSString *title = [NSString stringWithFormat:TGLocalized(@"OnegramVoiceChat.VolumeFormat"), [NSString stringWithFormat:@"%d%%", volume / 100]];
                [actions addObject:[self action:title type:0 block:^{
                    [self->_session setVolume:volume forPeerId:peerId];
                }]];
            }

            if (_state.canManageCall && !TGPeerIdIsChannel(peerId))
            {
                [actions addObject:[self action:TGLocalized(@"VoiceChat.RemovePeer") type:2 block:^{
                    [self confirmRemovePeerId:peerId];
                }]];
            }
        }
    }

    if (actions.count != 0)
    {
        NSString *title = info[@"title"];
        [self presentMenuWithTitle:title actions:actions sourceView:sourceView];
    }
}

- (void)confirmRemovePeerId:(int64_t)peerId
{
    TGUser *user = [TGDatabaseInstance() loadUser:peerId];
    TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:_session.peerId];
    if (user == nil || conversation == nil)
        return;

    NSString *key = conversation.isChannelGroup ? @"VoiceChat.RemovePeerConfirmation" : @"VoiceChat.RemovePeerConfirmationChannel";
    NSString *message = [NSString stringWithFormat:TGLocalized(key), user.displayName];
    __weak TGVoiceChatController *weakSelf = self;
    [TGCustomAlertView presentAlertWithTitle:nil message:message cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:TGLocalized(@"VoiceChat.RemovePeerRemove") destructive:true completionBlock:^(bool okButtonPressed) {
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf != nil && okButtonPressed)
        {
            TGChannelBannedRights *rights = [[TGChannelBannedRights alloc] initWithBanReadMessages:true banSendMessages:true banSendMedia:true banSendStickers:true banSendGifs:true banSendGames:true banSendInline:true banEmbedLinks:true timeout:0x7FFFFFFF];
            SSignal *signal = [TGChannelManagementSignals updateChannelBannedRightsAndGetMembership:conversation.conversationId accessHash:conversation.accessHash user:user rights:rights];
            [strongSelf->_actionDisposable setDisposable:[signal startWithNext:nil]];
        }
    } disableKeyboardWorkaround:false];
}

- (void)openChatWithPeerId:(int64_t)peerId
{
    __weak TGVoiceChatController *weakSelf = self;
    [self animateOutWithCompletion:^{
        TGVoiceChatController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        TGConversation *conversation = nil;
        if (!TGPeerIdIsUser(peerId))
            conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
        [[TGInterfaceManager instance] navigateToConversationWithId:peerId conversation:conversation];
    }];
}

- (void)actionButtonPress:(UILongPressGestureRecognizer *)gesture
{
    TGGroupCallSessionState *state = _state;
    if (state == nil)
        return;

    bool isEnd = gesture.state == UIGestureRecognizerStateEnded || gesture.state == UIGestureRecognizerStateCancelled;
    CGPoint point = [gesture locationInView:_actionButton];
    bool inside = [_actionButton isPointInsideButton:point];

    if (state.isScheduled)
    {
        if (gesture.state == UIGestureRecognizerStateBegan)
        {
            [_actionButton setPressing:true];
            return;
        }
        if (!isEnd)
            return;
        [_actionButton setPressing:false];
        if (inside && gesture.state == UIGestureRecognizerStateEnded)
        {
            if (state.canManageCall)
            {
                [_session startScheduledCall];
            }
            else
            {
                if (!state.info.scheduleStartSubscribed)
                    [self presentToastWithText:TGLocalized(@"VoiceChat.ReminderNotify")];
                [_session toggleScheduledSubscription];
            }
        }
        return;
    }

    if (state.joinState != 2 || state.networkState != 1)
        return;

    if (!state.isMuted || state.canUnmute)
    {
        if (gesture.state == UIGestureRecognizerStateBegan)
        {
            [_actionButton setPressing:true];
            _pressTimestamp = 0.0;
            [_pressTimer invalidate];
            _pressTimer = [TGTimerTarget scheduledMainThreadTimerWithTarget:self action:@selector(pressTimerFired) interval:0.185 repeat:false];
        }
        else
        {
            if (!isEnd)
                return;
            if (_pressTimer != nil)
            {
                [_pressTimer invalidate];
                _pressTimer = nil;
                _pushingToTalk = false;
                [_actionButton setPressing:false];
                if (gesture.state == UIGestureRecognizerStateEnded)
                    [_session toggleMute];
            }
            else if (_pushingToTalk && _pressTimestamp > DBL_EPSILON && CFAbsoluteTimeGetCurrent() < _pressTimestamp + 0.5)
            {
                _pushingToTalk = false;
                [_actionButton setPressing:false];
                [_session setMuted:false];
            }
            else
            {
                _pushingToTalk = false;
                [_actionButton setPressing:false];
                [_session setMuted:true];
            }
            [self applyState:_session.currentState];
        }
        return;
    }

    if (gesture.state != UIGestureRecognizerStateBegan)
    {
        if (isEnd)
        {
            [_actionButton setPressing:false];
            if (inside && gesture.state == UIGestureRecognizerStateEnded)
            {
                [_session raiseHand];
                [_actionButton playRandomHandAnimation];
            }
        }
    }
    else
    {
        [_actionButton setPressing:true];
    }
}

- (void)pressTimerFired
{
    _pressTimer = nil;
    _pressTimestamp = CFAbsoluteTimeGetCurrent();
    if (_state.isMuted)
    {
        _pushingToTalk = true;
        [_session setMuted:false];
    }
    [self applyState:_session.currentState];
}

@end
