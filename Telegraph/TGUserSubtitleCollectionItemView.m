#import "TGUserSubtitleCollectionItemView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGPresentation.h"
#import "TGSimpleImageView.h"

@implementation TGUserSubtitleCollectionItemView
{
    TGLetteredAvatarView *_avatarView;
    UILabel *_titleLabel;
    UILabel *_subtitleLabel;
    UILabel *_commentLabel;
    TGSimpleImageView *_disclosureIndicator;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        _avatarView = [[TGLetteredAvatarView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 40.0f, 40.0f)];
        [_avatarView setSingleFontSize:16.0f doubleFontSize:16.0f useBoldFont:false];
        [self.contentView addSubview:_avatarView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.font = TGMediumSystemFontOfSize(16.0f);
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.contentView addSubview:_titleLabel];

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.backgroundColor = [UIColor clearColor];
        _subtitleLabel.font = TGSystemFontOfSize(13.0f);
        _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.contentView addSubview:_subtitleLabel];

        _commentLabel = [[UILabel alloc] init];
        _commentLabel.backgroundColor = [UIColor clearColor];
        _commentLabel.font = TGSystemFontOfSize(14.0f);
        _commentLabel.numberOfLines = 3;
        _commentLabel.lineBreakMode = NSLineBreakByWordWrapping;
        [self.contentView addSubview:_commentLabel];

        _disclosureIndicator = [[TGSimpleImageView alloc] init];
        [self.contentView addSubview:_disclosureIndicator];

        self.separatorInset = 69.0f;
    }
    return self;
}

- (void)setPresentation:(TGPresentation *)presentation
{
    [super setPresentation:presentation];

    _titleLabel.textColor = presentation.pallete.collectionMenuTextColor;
    _subtitleLabel.textColor = presentation.pallete.collectionMenuVariantColor;
    _commentLabel.textColor = presentation.pallete.collectionMenuTextColor;
    if ([TGPresentation classicThemeStyle])
        _disclosureIndicator.image = [TGPresentation classicIOS6ResourceImage:@"MenuDisclosureIndicator"];
    else
        _disclosureIndicator.image = presentation.images.collectionMenuDisclosureIcon;
}

- (void)setUser:(TGUser *)user subtitle:(NSString *)subtitle comment:(NSString *)comment showsDisclosure:(bool)showsDisclosure
{
    _titleLabel.text = user.displayName;
    _subtitleLabel.text = subtitle;
    _commentLabel.text = comment;
    _commentLabel.hidden = comment.length == 0;
    _disclosureIndicator.hidden = !showsDisclosure;

    UIImage *placeholder = [self.presentation.images avatarPlaceholderWithDiameter:40.0f];
    if (user.photoFullUrlSmall.length != 0)
    {
        if (!TGStringCompare([_avatarView currentUrl], user.photoFullUrlSmall))
            [_avatarView loadImage:user.photoFullUrlSmall filter:@"circle:40x40" placeholder:placeholder];
    }
    else
    {
        [_avatarView loadUserPlaceholderWithSize:CGSizeMake(40.0f, 40.0f) uid:user.uid firstName:user.firstName lastName:user.lastName placeholder:placeholder];
    }
    [self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGRect bounds = self.bounds;
    CGFloat classicInset = [TGPresentation classicThemeStyle] ? 10.0f : 0.0f;
    UIEdgeInsets safeAreaInset = self.safeAreaInset;
    CGFloat left = classicInset + 15.0f + safeAreaInset.left;
    CGFloat right = bounds.size.width - 15.0f - classicInset - safeAreaInset.right;

    _avatarView.frame = CGRectMake(left, 9.0f, 40.0f, 40.0f);

    if (!_disclosureIndicator.hidden)
    {
        CGSize iconSize = _disclosureIndicator.image != nil ? _disclosureIndicator.image.size : CGSizeZero;
        _disclosureIndicator.frame = CGRectMake(right - iconSize.width, floorf((52.0f - iconSize.height) / 2.0f), iconSize.width, iconSize.height);
        right = CGRectGetMinX(_disclosureIndicator.frame) - 8.0f;
    }

    CGFloat textX = left + 40.0f + 14.0f;
    CGFloat textWidth = MAX(0.0f, right - textX);
    _titleLabel.frame = CGRectMake(textX, 9.0f, textWidth, 20.0f);
    _subtitleLabel.frame = CGRectMake(textX, 30.0f, textWidth, 17.0f);
    if (!_commentLabel.hidden)
    {
        CGSize size = [_commentLabel sizeThatFits:CGSizeMake(textWidth, 60.0f)];
        CGFloat height = ceilf(size.height);
        if (height > 60.0f)
            height = 60.0f;
        _commentLabel.frame = CGRectMake(textX, 52.0f, textWidth, height);
    }
}

@end
