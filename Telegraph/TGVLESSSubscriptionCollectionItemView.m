#import "TGVLESSSubscriptionCollectionItemView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGPresentation.h"
#import "TGVLESSSubscriptionCollectionItem.h"

@implementation TGVLESSSubscriptionCollectionItemView
{
    UILabel *_titleLabel;
    UILabel *_expiryLabel;
    UILabel *_trafficLabel;
    UIView *_progressTrack;
    UIView *_progressFill;
    UILabel *_statusLabel;
    UILabel *_announceLabel;
    float _progress;
    bool _expiryIsWarning;
    bool _statusIsError;
}

+ (UIFont *)titleFont
{
    return TGBoldSystemFontOfSize(17.0f);
}

+ (UIFont *)detailFont
{
    return TGSystemFontOfSize(13.0f);
}

+ (UIFont *)announceFont
{
    return TGSystemFontOfSize(14.0f);
}

+ (CGFloat)contentWidthForWidth:(CGFloat)width safeAreaInset:(UIEdgeInsets)safeAreaInset
{
    CGFloat sideInset = ([TGPresentation classicThemeStyle] ? 10.0f : 0.0f) + 15.0f;
    CGFloat contentWidth = width - sideInset * 2.0f - safeAreaInset.left - safeAreaInset.right;
    return contentWidth > 0.0f ? contentWidth : 0.0f;
}

static CGFloat TGVLESSNumberOfLinesHeight(NSString *text, UIFont *font, CGFloat width)
{
    if (text.length == 0 || width <= 0.0f)
        return 0.0f;
    return ceilf([text sizeWithFont:font constrainedToSize:CGSizeMake(width, 10000.0f) lineBreakMode:NSLineBreakByWordWrapping].height);
}

+ (CGFloat)heightForItem:(TGVLESSSubscriptionCollectionItem *)item width:(CGFloat)width
{
    CGFloat height = 33.0f;
    if (item.traffic.length != 0)
        height += item.trafficProgress >= 0.0f ? 29.0f : 21.0f;
    if (item.status.length != 0)
        height += TGVLESSNumberOfLinesHeight(item.status, [self detailFont], width) + 5.0f;
    if (item.announce.length != 0)
        height += TGVLESSNumberOfLinesHeight(item.announce, [self announceFont], width) + 8.0f;
    return height + 12.0f;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.font = [TGVLESSSubscriptionCollectionItemView titleFont];
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self addSubview:_titleLabel];

        _expiryLabel = [[UILabel alloc] init];
        _expiryLabel.backgroundColor = [UIColor clearColor];
        _expiryLabel.font = [TGVLESSSubscriptionCollectionItemView detailFont];
        _expiryLabel.textAlignment = NSTextAlignmentRight;
        [self addSubview:_expiryLabel];

        _trafficLabel = [[UILabel alloc] init];
        _trafficLabel.backgroundColor = [UIColor clearColor];
        _trafficLabel.font = [TGVLESSSubscriptionCollectionItemView detailFont];
        _trafficLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self addSubview:_trafficLabel];

        _progressTrack = [[UIView alloc] init];
        _progressTrack.layer.cornerRadius = 1.5f;
        _progressTrack.clipsToBounds = true;
        [self addSubview:_progressTrack];

        _progressFill = [[UIView alloc] init];
        [_progressTrack addSubview:_progressFill];

        _statusLabel = [[UILabel alloc] init];
        _statusLabel.backgroundColor = [UIColor clearColor];
        _statusLabel.font = [TGVLESSSubscriptionCollectionItemView detailFont];
        _statusLabel.numberOfLines = 0;
        _statusLabel.lineBreakMode = NSLineBreakByWordWrapping;
        [self addSubview:_statusLabel];

        _announceLabel = [[UILabel alloc] init];
        _announceLabel.backgroundColor = [UIColor clearColor];
        _announceLabel.font = [TGVLESSSubscriptionCollectionItemView announceFont];
        _announceLabel.numberOfLines = 0;
        _announceLabel.lineBreakMode = NSLineBreakByWordWrapping;
        [self addSubview:_announceLabel];
    }
    return self;
}

- (void)setPresentation:(TGPresentation *)presentation
{
    [super setPresentation:presentation];
    [self updateColors];
}

- (void)updateColors
{
    TGPresentationPallete *pallete = self.presentation.pallete;
    _titleLabel.textColor = pallete.collectionMenuTextColor;
    _expiryLabel.textColor = _expiryIsWarning ? pallete.collectionMenuDestructiveColor : pallete.collectionMenuVariantColor;
    _trafficLabel.textColor = pallete.collectionMenuVariantColor;
    _statusLabel.textColor = _statusIsError ? pallete.collectionMenuDestructiveColor : pallete.collectionMenuVariantColor;
    _announceLabel.textColor = pallete.collectionMenuTextColor;
    _progressTrack.backgroundColor = pallete.collectionMenuSeparatorColor;
    _progressFill.backgroundColor = _progress >= 0.9f ? pallete.collectionMenuDestructiveColor : pallete.collectionMenuAccentColor;
}

- (void)setItem:(TGVLESSSubscriptionCollectionItem *)item
{
    _titleLabel.text = item.title;
    _expiryLabel.text = item.expiry;
    _expiryIsWarning = item.expiryIsWarning;
    _trafficLabel.text = item.traffic;
    _trafficLabel.hidden = item.traffic.length == 0;
    _progress = item.traffic.length == 0 ? -1.0f : item.trafficProgress;
    _progressTrack.hidden = _progress < 0.0f;
    _statusLabel.text = item.status;
    _statusIsError = item.statusIsError;
    _announceLabel.text = item.announce;
    [self updateColors];
    [self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGFloat sideInset = ([TGPresentation classicThemeStyle] ? 10.0f : 0.0f) + 15.0f;
    UIEdgeInsets safeAreaInset = self.safeAreaInset;
    CGFloat contentWidth = [TGVLESSSubscriptionCollectionItemView contentWidthForWidth:self.bounds.size.width safeAreaInset:safeAreaInset];
    CGFloat left = sideInset + safeAreaInset.left;

    CGFloat expiryWidth = 0.0f;
    if (_expiryLabel.text.length != 0)
        expiryWidth = MIN(ceilf([_expiryLabel.text sizeWithFont:_expiryLabel.font].width), floorf(contentWidth / 2.0f));
    CGFloat spacing = expiryWidth > 0.0f ? 8.0f : 0.0f;
    CGFloat titleWidth = MAX(0.0f, contentWidth - expiryWidth - spacing);
    _titleLabel.frame = CGRectMake(left, 11.0f, titleWidth, 22.0f);
    _expiryLabel.frame = CGRectMake(left + contentWidth - expiryWidth, 13.0f, expiryWidth, 18.0f);

    CGFloat cursorY = 33.0f;
    if (!_trafficLabel.hidden)
    {
        _trafficLabel.frame = CGRectMake(left, 37.0f, contentWidth, 17.0f);
        if (_progress >= 0.0f)
        {
            _progressTrack.frame = CGRectMake(left, 59.0f, contentWidth, 3.0f);
            CGFloat fillWidth = floorf(contentWidth * MIN(1.0f, MAX(0.0f, _progress)));
            _progressFill.frame = CGRectMake(0.0f, 0.0f, fillWidth, 3.0f);
            cursorY = 62.0f;
        }
        else
        {
            cursorY = 54.0f;
        }
    }

    if (_statusLabel.text.length != 0)
    {
        CGFloat statusHeight = TGVLESSNumberOfLinesHeight(_statusLabel.text, _statusLabel.font, contentWidth);
        _statusLabel.frame = CGRectMake(left, cursorY, contentWidth, statusHeight);
        cursorY += statusHeight + 5.0f;
    }
    if (_announceLabel.text.length != 0)
    {
        CGFloat announceHeight = TGVLESSNumberOfLinesHeight(_announceLabel.text, _announceLabel.font, contentWidth);
        _announceLabel.frame = CGRectMake(left, cursorY, contentWidth, announceHeight);
    }
}

@end
