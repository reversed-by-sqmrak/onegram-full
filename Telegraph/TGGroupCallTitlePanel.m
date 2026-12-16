#import "TGGroupCallTitlePanel.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGLetteredAvatarView.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGTimerTarget.h"

#import "TGDatabase.h"
#import "TGPresentation.h"
#import "TGPresentationImages.h"
#import "TGGroupCallInfo.h"
#import "TGGroupCallSummary.h"

@implementation TGGroupCallTitlePanel
{
    UILabel *_titleLabel;
    UILabel *_textLabel;
    UIView *_avatarsContainer;
    NSMutableArray *_avatarViews;
    UIButton *_joinButton;
    UIImageView *_joinBackgroundView;
    UILabel *_joinLabel;
    UIView *_separatorView;
    TGGroupCallSummary *_summary;
    NSTimer *_countdownTimer;
}

- (instancetype)init
{
    self = [super initWithFrame:CGRectZero];
    if (self != nil)
    {
        self.backgroundColor = [[UIColor alloc] initWithRed:0.9686274528503418 green:0.9686274528503418 blue:0.9686274528503418 alpha:1.0];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.font = TGSemiboldSystemFontOfSize(15.0);
        [self addSubview:_titleLabel];

        _textLabel = [[UILabel alloc] init];
        _textLabel.backgroundColor = [UIColor clearColor];
        _textLabel.font = TGSystemFontOfSize(13.0);
        [self addSubview:_textLabel];

        _avatarsContainer = [[UIView alloc] init];
        _avatarsContainer.userInteractionEnabled = false;
        [self addSubview:_avatarsContainer];

        _avatarViews = [[NSMutableArray alloc] init];

        _joinBackgroundView = [[UIImageView alloc] init];
        _joinBackgroundView.layer.cornerRadius = 14.0;
        _joinBackgroundView.clipsToBounds = true;
        [self addSubview:_joinBackgroundView];

        _joinLabel = [[UILabel alloc] init];
        _joinLabel.backgroundColor = [UIColor clearColor];
        _joinLabel.textColor = [UIColor whiteColor];
        _joinLabel.font = TGSemiboldSystemFontOfSize(15.0);
        _joinLabel.textAlignment = NSTextAlignmentCenter;
        [_joinBackgroundView addSubview:_joinLabel];

        _joinButton = [UIButton buttonWithType:UIButtonTypeCustom];
        [_joinButton addTarget:self action:@selector(joinButtonPressed) forControlEvents:UIControlEventTouchUpInside];
        [_joinButton addTarget:self action:@selector(joinButtonHighlighted) forControlEvents:(UIControlEventTouchDown | UIControlEventTouchDragEnter)];
        [_joinButton addTarget:self action:@selector(joinButtonUnhighlighted) forControlEvents:(UIControlEventTouchDragExit | UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel)];
        [self addSubview:_joinButton];

        _separatorView = [[UIView alloc] init];
        [self addSubview:_separatorView];

        UITapGestureRecognizer *tapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapGesture:)];
        [self addGestureRecognizer:tapGesture];
    }
    return self;
}

- (void)dealloc
{
    [_countdownTimer invalidate];
}

- (void)setPresentation:(TGPresentation *)presentation
{
    [super setPresentation:presentation];
    self.backgroundColor = presentation.pallete.barBackgroundColor;
    _titleLabel.textColor = presentation.pallete.navigationTitleColor;
    _textLabel.textColor = presentation.pallete.navigationSubtitleColor;
    _separatorView.backgroundColor = presentation.pallete.barSeparatorColor;
    [self updateJoinButton];
}

- (void)joinButtonHighlighted
{
    _joinBackgroundView.alpha = 0.6;
}

- (void)joinButtonUnhighlighted
{
    [UIView animateWithDuration:0.2 animations:^
    {
        self->_joinBackgroundView.alpha = 1.0;
    }];
}

- (void)joinButtonPressed
{
    if (_joinPressed != nil)
        _joinPressed();
}

- (void)tapGesture:(UITapGestureRecognizer *)gesture
{
    if (gesture.state == UIGestureRecognizerStateEnded && _joinPressed != nil)
        _joinPressed();
}

- (UIImage *)scheduledGradientImage
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(100.0, 1.0), false, 1.0);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();

    UIColor *startColor = [[UIColor alloc] initWithRed:0.364705890417099 green:0.30588236451148987 blue:0.8196078538894653 alpha:1.0];
    UIColor *endColor = [[UIColor alloc] initWithRed:0.9176470637321472 green:0.26274511218070984 blue:0.43529412150382996 alpha:1.0];
    NSArray *colors = @[(__bridge id)startColor.CGColor, (__bridge id)endColor.CGColor];
    CGFloat locations[2] = {0.0, 1.0};
    CGGradientRef gradient = CGGradientCreateWithColors(colorSpace, (__bridge CFArrayRef)colors, locations);
    CGContextDrawLinearGradient(context, gradient, CGPointMake(0.0, 0.0), CGPointMake(100.0, 0.0), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(colorSpace);

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (NSString *)countdownString
{
    int32_t scheduleDate = _summary.info.scheduleDate;
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    int32_t remaining = scheduleDate - (int32_t)now;
    if (remaining <= 0)
        remaining = 0;

    if (remaining < 86400)
    {
        if (remaining < 3600)
            return [NSString stringWithFormat:@"%02d:%02d", remaining / 60 % 60, remaining % 60];
        return [NSString stringWithFormat:@"%d:%02d:%02d", remaining / 3600, remaining / 60 % 60, remaining % 60];
    }
    return [effectiveLocalization() getPluralized:@"MessageTimer.Days" count:remaining / 86400];
}

- (void)updateJoinButton
{
    int32_t scheduleDate = _summary.info.scheduleDate;
    if (scheduleDate != 0)
    {
        _joinBackgroundView.image = [self scheduledGradientImage];
        _joinBackgroundView.backgroundColor = nil;
        _joinLabel.text = [self countdownString];
    }
    else
    {
        _joinBackgroundView.image = nil;
        UIColor *accentColor = self.presentation.pallete.accentColor;
        _joinBackgroundView.backgroundColor = accentColor != nil ? accentColor : TGAccentColor();
        _joinLabel.text = [TGLocalized(@"VoiceChat.PanelJoin") uppercaseString];
    }
    [self setNeedsLayout];
}

- (void)countdownTimerEvent
{
    [self updateJoinButton];
}

- (void)setSummary:(TGGroupCallSummary *)summary
{
    _summary = summary;
    TGGroupCallInfo *info = summary.info;

    NSString *title = info.title;
    _titleLabel.text = title.length != 0 ? title : TGLocalized(@"VoiceChat.Title");

    if (info.scheduleDate != 0)
        _textLabel.text = TGLocalized(@"VoiceChat.Scheduled");
    else if (info.participantsCount != 0)
        _textLabel.text = [effectiveLocalization() getPluralized:@"VoiceChat.Panel.Members" count:info.participantsCount];
    else
        _textLabel.text = TGLocalized(@"VoiceChat.Panel.TapToJoin");

    [_countdownTimer invalidate];
    _countdownTimer = nil;
    if (info.scheduleDate != 0)
        _countdownTimer = [TGTimerTarget scheduledMainThreadTimerWithTarget:self action:@selector(countdownTimerEvent) interval:1.0 repeat:true];

    NSArray *topParticipantPeerIds = summary.topParticipantPeerIds;
    while (_avatarViews.count < topParticipantPeerIds.count)
    {
        UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 35.0, 35.0)];
        container.layer.cornerRadius = 17.5;

        TGLetteredAvatarView *avatarView = [[TGLetteredAvatarView alloc] initWithFrame:CGRectMake(1.5, 1.5, 32.0, 32.0)];
        [avatarView setSingleFontSize:14.0 doubleFontSize:14.0 useBoldFont:false];
        [container addSubview:avatarView];
        [_avatarsContainer insertSubview:container atIndex:0];
        [_avatarViews addObject:container];
    }

    UIImage *placeholder = nil;
    TGPresentation *presentation = self.presentation;
    if (presentation != nil)
        placeholder = [presentation.images avatarPlaceholderWithDiameter:32.0];

    for (NSUInteger index = 0; index < _avatarViews.count; index++)
    {
        UIView *container = _avatarViews[index];
        bool hidden = index >= topParticipantPeerIds.count;
        container.hidden = hidden;
        container.backgroundColor = self.backgroundColor;
        if (!hidden)
        {
            TGLetteredAvatarView *avatarView = (TGLetteredAvatarView *)[container.subviews firstObject];
            int64_t peerId = [topParticipantPeerIds[index] longLongValue];
            if (TGPeerIdIsUser(peerId))
            {
                TGUser *user = [TGDatabaseInstance() loadUser:peerId];
                if (user.photoUrlSmall.length != 0)
                {
                    [avatarView loadImage:user.photoUrlSmall filter:@"circle:32x32" placeholder:placeholder];
                }
                else
                {
                    [avatarView loadUserPlaceholderWithSize:CGSizeMake(32.0, 32.0) uid:peerId firstName:user.firstName lastName:user.lastName placeholder:placeholder];
                }
            }
            else
            {
                TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
                if (conversation.chatPhotoSmall.length != 0)
                {
                    [avatarView loadImage:conversation.chatPhotoSmall filter:@"circle:32x32" placeholder:placeholder];
                }
                else
                {
                    [avatarView loadGroupPlaceholderWithSize:CGSizeMake(32.0, 32.0) conversationId:peerId title:conversation.chatTitle placeholder:placeholder];
                }
            }
        }
    }

    [self updateJoinButton];
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGRect bounds = self.bounds;
    UIEdgeInsets safeAreaInset = self.safeAreaInset;
    CGFloat safeLeft = safeAreaInset.left;
    CGFloat safeRight = safeAreaInset.right;

    CGSize joinLabelSize = [_joinLabel sizeThatFits:CGSizeMake(150.0, CGFLOAT_MAX)];
    CGFloat joinWidth = ceil(joinLabelSize.width) + 20.0;
    CGFloat joinHeight = 28.0;
    CGRect joinBackgroundFrame = CGRectMake(floor(bounds.size.width - safeRight - 7.0 - joinWidth), floor((bounds.size.height - joinHeight) * 0.5), joinWidth, joinHeight);
    _joinBackgroundView.frame = joinBackgroundFrame;
    _joinLabel.frame = _joinBackgroundView.bounds;
    _joinButton.frame = CGRectInset(joinBackgroundFrame, -8.0, -8.0);

    NSUInteger visibleAvatarCount = 0;
    for (UIView *avatarView in _avatarViews)
    {
        if (!avatarView.hidden)
            visibleAvatarCount++;
    }

    CGFloat avatarsWidth = 0.0;
    if (visibleAvatarCount != 0)
        avatarsWidth = (CGFloat)(visibleAvatarCount - 1) * 24.0 + 35.0;

    _avatarsContainer.frame = CGRectMake(floor((bounds.size.width - avatarsWidth) * 0.5), floor((bounds.size.height - 35.0) * 0.5), avatarsWidth, 35.0);

    NSUInteger visibleIndex = 0;
    for (UIView *avatarView in _avatarViews)
    {
        if (!avatarView.hidden)
        {
            avatarView.frame = CGRectMake((CGFloat)visibleIndex * 24.0, 0.0, 35.0, 35.0);
            visibleIndex++;
        }
    }

    CGFloat availableTitleWidth = 0.0;
    if (visibleAvatarCount == 0)
        availableTitleWidth = MAX(0.0, joinBackgroundFrame.origin.x - safeLeft - 16.0 - 8.0);
    else
        availableTitleWidth = MAX(0.0, _avatarsContainer.frame.origin.x - safeLeft - 16.0 - 8.0);

    CGSize titleSize = [_titleLabel sizeThatFits:CGSizeMake(availableTitleWidth, CGFLOAT_MAX)];
    CGSize textSize = [_textLabel sizeThatFits:CGSizeMake(availableTitleWidth, CGFLOAT_MAX)];
    CGFloat labelX = safeLeft + 16.0;

    _titleLabel.frame = CGRectMake(labelX, 9.0, MIN(ceil(titleSize.width), availableTitleWidth), ceil(titleSize.height));
    _textLabel.frame = CGRectMake(labelX, CGRectGetMaxY(_titleLabel.frame) + 1.0, MIN(ceil(textSize.width), availableTitleWidth), ceil(textSize.height));
    _separatorView.frame = CGRectMake(0.0, bounds.size.height - TGScreenPixel, bounds.size.width, TGScreenPixel);
}

@end
