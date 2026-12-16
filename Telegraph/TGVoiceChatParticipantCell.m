#import "TGVoiceChatParticipantCell.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "TGPresentation.h"
#import "TGVoiceChatAnimationView.h"
#import "TGVoiceBlobView.h"
#import "TGVoiceChatMicrophoneView.h"
#import "TGVoiceChatParticipantItem.h"

@interface TGVoiceChatParticipantCell () {
    TGLetteredAvatarView *_avatarView;
    TGVoiceBlobView *_blobView;
    UILabel *_titleLabel;
    UILabel *_statusLabel;
    TGVoiceChatMicrophoneView *_microphoneView;
    UIView *_handContainer;
    TGVoiceChatAnimationView *_handView;
    UIImageView *_invitedView;
    UIView *_separatorView;
    NSTimer *_silenceTimer;
    float _avatarScale;
    bool _showsSeparator;
    TGVoiceChatParticipantItem *_item;
}

@end

static UIImage *TGVoiceChatParticipantInviteIcon(UIColor *color)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30.0f, 30.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(context, color.CGColor);
    CGContextSetFillColorWithColor(context, color.CGColor);
    CGContextSetLineWidth(context, 1.66f);
    CGContextSetLineCap(context, kCGLineCapRound);
    CGContextStrokeEllipseInRect(context, CGRectMake(7.5f, 6.0f, 9.0f, 9.0f));
    CGContextBeginPath(context);
    CGContextAddArc(context, 12.0f, 25.0f, 7.5f, 3.1415927f, 6.2831855f, 0);
    CGContextStrokePath(context);
    CGContextMoveToPoint(context, 23.0f, 10.0f);
    CGContextAddLineToPoint(context, 23.0f, 18.0f);
    CGContextMoveToPoint(context, 19.0f, 14.0f);
    CGContextAddLineToPoint(context, 27.0f, 14.0f);
    CGContextStrokePath(context);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

@implementation TGVoiceChatParticipantCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self != nil)
    {
        self.backgroundColor = [UIColor colorWithRed:0.172549f green:0.172549f blue:0.180392f alpha:1.0f];
        self.contentView.backgroundColor = [UIColor colorWithRed:0.172549f green:0.172549f blue:0.180392f alpha:1.0f];
        UIView *selectedView = [[UIView alloc] init];
        selectedView.backgroundColor = [UIColor colorWithRed:0.227451f green:0.227451f blue:0.235294f alpha:1.0f];
        self.selectedBackgroundView = selectedView;

        _avatarScale = 1.0f;

        _blobView = [[TGVoiceBlobView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 68.0f, 68.0f) maxLevel:1.5f smallBlobRange:(TGVoiceBlobRange){0.0f, 0.0f} mediumBlobRange:(TGVoiceBlobRange){0.69f, 0.87f} bigBlobRange:(TGVoiceBlobRange){0.71f, 1.0f} mediumAlpha:0.3f bigAlpha:0.15f];
        CAShapeLayer *maskLayer = [[CAShapeLayer alloc] init];
        maskLayer.frame = _blobView.bounds;
        maskLayer.fillRule = kCAFillRuleEvenOdd;
        CGMutablePathRef maskPath = CGPathCreateMutable();
        CGPathAddEllipseInRect(maskPath, NULL, CGRectInset(_blobView.bounds, 14.0f, 14.0f));
        CGPathAddRect(maskPath, NULL, _blobView.bounds);
        maskLayer.path = maskPath;
        CGPathRelease(maskPath);
        _blobView.layer.mask = maskLayer;
        _blobView.hidden = true;
        [self.contentView addSubview:_blobView];

        _avatarView = [[TGLetteredAvatarView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 40.0f, 40.0f)];
        [_avatarView setSingleFontSize:16.0f doubleFontSize:16.0f useBoldFont:false];
        [self.contentView addSubview:_avatarView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.textColor = [UIColor whiteColor];
        _titleLabel.font = TGSystemFontOfSize(17.0f);
        [self.contentView addSubview:_titleLabel];

        _statusLabel = [[UILabel alloc] init];
        _statusLabel.backgroundColor = [UIColor clearColor];
        _statusLabel.font = TGSystemFontOfSize(14.0f);
        [self.contentView addSubview:_statusLabel];

        _microphoneView = [[TGVoiceChatMicrophoneView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 36.0f, 36.0f)];
        [self.contentView addSubview:_microphoneView];

        _handContainer = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 36.0f, 36.0f)];
        _handContainer.backgroundColor = [TGPresentation current].pallete.accentColor;
        _handContainer.userInteractionEnabled = false;
        _handView = [[TGVoiceChatAnimationView alloc] initWithFrame:_handContainer.bounds];
        _handContainer.layer.mask = _handView.layer;
        _handContainer.hidden = true;
        [self.contentView addSubview:_handContainer];

        _invitedView = [[UIImageView alloc] initWithImage:TGVoiceChatParticipantInviteIcon([UIColor colorWithRed:0.592157f green:0.592157f blue:0.592157f alpha:1.0f])];
        _invitedView.hidden = true;
        [self.contentView addSubview:_invitedView];

        _separatorView = [[UIView alloc] init];
        _separatorView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.08f];
        [self.contentView addSubview:_separatorView];
    }
    return self;
}

- (void)dealloc
{
    [_silenceTimer invalidate];
}

- (void)prepareForReuse
{
    [super prepareForReuse];
    [_silenceTimer invalidate];
    _silenceTimer = nil;
    [_blobView stopAnimatingWithDuration:0.0];
    _blobView.hidden = true;
    _avatarScale = 1.0f;
    _avatarView.transform = CGAffineTransformIdentity;
}

- (void)setItem:(TGVoiceChatParticipantItem *)item animated:(bool)animated
{
    if ([_item isEqualToItem:item])
        return;

    TGVoiceChatParticipantItem *previousItem = _item;
    _item = item;

    bool samePeer = previousItem != nil && previousItem.peerId == item.peerId;
    bool sameItemAndAnimated = samePeer && animated;

    _titleLabel.text = item.title;

    if (sameItemAndAnimated && !TGStringCompare(previousItem.status, item.status))
    {
        UILabel *oldStatusLabel = [[UILabel alloc] initWithFrame:_statusLabel.frame];
        oldStatusLabel.backgroundColor = [UIColor clearColor];
        oldStatusLabel.font = _statusLabel.font;
        oldStatusLabel.textColor = _statusLabel.textColor;
        oldStatusLabel.text = _statusLabel.text;
        [self.contentView addSubview:oldStatusLabel];
        _statusLabel.alpha = 0.0f;

        TGVoiceChatParticipantCell *strongSelf = self;
        [UIView animateWithDuration:0.3 animations:^{
            oldStatusLabel.alpha = 0.0f;
            strongSelf->_statusLabel.alpha = 1.0f;
        } completion:^(BOOL finished) {
            (void)finished;
            [oldStatusLabel removeFromSuperview];
        }];
    }

    _statusLabel.text = item.status;
    _statusLabel.textColor = item.statusColor;

    if (!samePeer || TGStringCompare(previousItem.avatarUrl, item.avatarUrl) != 1)
    {
        UIImage *placeholder = [[TGPresentation current].images avatarPlaceholderWithDiameter:40.0f];
        if (item.avatarUrl.length != 0)
        {
            [_avatarView loadImage:item.avatarUrl filter:@"circle:40x40" placeholder:placeholder];
        }
        else if (item.isUser)
        {
            [_avatarView loadUserPlaceholderWithSize:CGSizeMake(40.0f, 40.0f) uid:item.peerId firstName:item.firstName lastName:item.lastName placeholder:placeholder];
        }
        else
        {
            [_avatarView loadGroupPlaceholderWithSize:CGSizeMake(40.0f, 40.0f) conversationId:item.peerId title:item.title placeholder:placeholder];
        }
    }

    _microphoneView.hidden = item.icon != 0;
    _invitedView.hidden = item.icon != 2;

    bool handContainerWasHidden = _handContainer.hidden;
    _handContainer.hidden = item.icon != 1;

    if (item.icon != 0)
    {
        if (item.icon == 1 && handContainerWasHidden)
        {
            if (sameItemAndAnimated)
                [_handView playAnimationNamed:@"anim_hand1"];
            else
                [_handView showLastFrameOfAnimationNamed:@"anim_hand1"];
        }
    }
    else
    {
        [_microphoneView setMuted:item.microphoneMuted color:item.microphoneColor animated:sameItemAndAnimated];
    }

    if (!samePeer)
    {
        [_blobView stopAnimatingWithDuration:0.0];
        _blobView.hidden = true;
    }
    if (item.wavesColor != nil)
        [_blobView setColor:item.wavesColor animated:sameItemAndAnimated];

    [self setNeedsLayout];
}

- (void)updateAudioLevel:(float)level
{
    if (_item == nil)
        return;

    bool blobWasHidden = _blobView.hidden;
    if (blobWasHidden && level > 0.0f && [TGVoiceBlobView morphingEnabled])
        _blobView.hidden = false;

    [_blobView updateLevel:level immediately:false];

    float scale = 1.0f;
    if (level <= 0.02f)
    {
        if (_silenceTimer == nil && [_blobView isAnimating])
            _silenceTimer = [TGTimerTarget scheduledMainThreadTimerWithTarget:self action:@selector(silenceTimerEvent) interval:1.0 repeat:false];
    }
    else
    {
        if (!_blobView.hidden)
            [_blobView startAnimating:false];
        [_silenceTimer invalidate];
        _silenceTimer = nil;

        float clampedLevel = level;
        if (clampedLevel > 1.0f)
            clampedLevel = 1.0f;
        scale = 1.03f + clampedLevel * 0.13f;
    }

    if (fabsf(scale - _avatarScale) > 0.005f)
    {
        _avatarScale = scale;
        float targetScale = scale;
        [UIView animateWithDuration:0.15 delay:0.0 options:(UIViewAnimationOptions)6 animations:^{
            _avatarView.transform = CGAffineTransformMakeScale(targetScale, targetScale);
        } completion:nil];
    }
}

- (void)silenceTimerEvent
{
    _silenceTimer = nil;
    [_blobView stopAnimatingWithDuration:0.75];
}

- (UIView *)avatarSnapshotSourceView
{
    return _avatarView;
}

- (void)setShowsSeparator:(bool)showsSeparator
{
    _showsSeparator = showsSeparator;
    _separatorView.hidden = !showsSeparator;
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGRect bounds = self.contentView.bounds;
    CGFloat pixel = TGScreenPixel;
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;

    _avatarView.bounds = CGRectMake(0.0f, 0.0f, 40.0f, 40.0f);
    CGFloat avatarY = floorf((height - 40.0f) * 0.5f);
    _avatarView.center = CGPointMake(8.0f + 20.0f, avatarY + 20.0f);
    _blobView.center = _avatarView.center;

    CGFloat titleMaxWidth = width - 58.0f - 46.0f;
    if (titleMaxWidth < 0.0f)
        titleMaxWidth = 0.0f;

    CGSize titleSize = [_titleLabel sizeThatFits:CGSizeMake(titleMaxWidth, FLT_MAX)];
    CGSize statusSize = [_statusLabel sizeThatFits:CGSizeMake(titleMaxWidth, FLT_MAX)];
    CGFloat titleHeight = ceilf(titleSize.height);
    CGFloat statusHeight = 0.0f;
    if (_statusLabel.text.length != 0)
        statusHeight = ceilf(statusSize.height) + 1.0f;

    CGFloat titleWidth = ceilf(titleSize.width);
    if (titleWidth > titleMaxWidth)
        titleWidth = titleMaxWidth;
    CGFloat statusWidth = ceilf(statusSize.width);
    if (statusWidth > titleMaxWidth)
        statusWidth = titleMaxWidth;

    CGFloat totalHeight = titleHeight + statusHeight;
    CGFloat titleY = floorf((height - totalHeight) * 0.5f);
    _titleLabel.frame = CGRectMake(58.0f, titleY, titleWidth, titleHeight);
    _statusLabel.frame = CGRectMake(58.0f, titleY + titleHeight + 1.0f, statusWidth, ceilf(statusSize.height));

    CGFloat microphoneX = width - 36.0f - 6.0f;
    CGFloat microphoneY = floorf((height - 36.0f) * 0.5f) + 1.0f;
    _microphoneView.frame = CGRectMake(microphoneX, microphoneY, 36.0f, 36.0f);
    _handContainer.frame = CGRectMake(microphoneX, microphoneY, 36.0f, 36.0f);
    _handView.frame = _handContainer.bounds;

    CGRect invitedBounds = _invitedView.bounds;
    _invitedView.frame = CGRectMake(microphoneX + floorf((36.0f - invitedBounds.size.width) * 0.5f), microphoneY + floorf((36.0f - invitedBounds.size.height) * 0.5f), invitedBounds.size.width, invitedBounds.size.height);

    _separatorView.frame = CGRectMake(58.0f, height - pixel, width - 58.0f, pixel);
}

@end
