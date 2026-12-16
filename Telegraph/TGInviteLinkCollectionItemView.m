#import "TGInviteLinkCollectionItemView.h"

#import "TGPresentation.h"
#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "TGSimpleImageView.h"

@implementation TGInviteLinkCollectionItemView
{
    TGSimpleImageView *_iconView;
    UILabel *_titleLabel;
    UILabel *_subtitleLabel;
    TGSimpleImageView *_disclosureIndicator;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        _iconView = [[TGSimpleImageView alloc] init];
        [[self contentView] addSubview:_iconView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.font = TGSystemFontOfSize(17.0f);
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [[self contentView] addSubview:_titleLabel];

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.backgroundColor = [UIColor clearColor];
        _subtitleLabel.font = TGSystemFontOfSize(13.0f);
        _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [[self contentView] addSubview:_subtitleLabel];

        _disclosureIndicator = [[TGSimpleImageView alloc] init];
        [[self contentView] addSubview:_disclosureIndicator];

        self.separatorInset = 65.0f;
    }
    return self;
}

- (void)setPresentation:(TGPresentation *)presentation
{
    [super setPresentation:presentation];

    _titleLabel.textColor = presentation.pallete.collectionMenuTextColor;
    _subtitleLabel.textColor = presentation.pallete.collectionMenuVariantColor;
    if ([TGPresentation classicThemeStyle])
        _disclosureIndicator.image = [TGPresentation classicIOS6ResourceImage:@"MenuDisclosureIndicator"];
    else
        _disclosureIndicator.image = presentation.images.collectionMenuDisclosureIcon;
    [self setNeedsLayout];
}

- (void)setIcon:(UIImage *)icon title:(NSString *)title subtitle:(NSString *)subtitle
{
    _iconView.image = icon;
    _titleLabel.text = title;
    _subtitleLabel.text = subtitle;
    [self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGRect bounds = self.bounds;
    CGFloat classicInset = [TGPresentation classicThemeStyle] ? 10.0f : 0.0f;
    UIEdgeInsets safeAreaInset = self.safeAreaInset;
    CGFloat leftInset = 15.0f + classicInset + safeAreaInset.left;

    _iconView.frame = CGRectMake(leftInset, floorf((bounds.size.height - 36.0f) * 0.5f), 36.0f, 36.0f);

    CGSize disclosureSize = _disclosureIndicator.image.size;
    _disclosureIndicator.frame = CGRectMake(bounds.size.width - disclosureSize.width - 15.0f - classicInset - safeAreaInset.right, floorf((bounds.size.height - disclosureSize.height) * 0.5f), disclosureSize.width, disclosureSize.height);

    CGFloat textX = leftInset + 36.0f + 14.0f;
    CGFloat textWidth = CGRectGetMinX(_disclosureIndicator.frame) - 8.0f - textX;
    _titleLabel.frame = CGRectMake(textX, 9.0f, textWidth, 21.0f);
    _subtitleLabel.frame = CGRectMake(textX, 31.0f, textWidth, 17.0f);
}

@end
