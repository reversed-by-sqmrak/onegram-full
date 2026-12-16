#import "TGOnegramAppIconCollectionItemView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGPresentation.h"

@implementation TGOnegramAppIconCollectionItemView
{
    UIImageView *_iconView;
    UILabel *_titleLabel;
    UILabel *_subtitleLabel;
    UIImageView *_checkView;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.separatorInset = 87.0f;

        _iconView = [[UIImageView alloc] init];
        _iconView.layer.cornerRadius = 10.0f;
        _iconView.layer.masksToBounds = true;
        [self addSubview:_iconView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.font = TGSystemFontOfSize(14.0f);
        [self addSubview:_titleLabel];

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.backgroundColor = [UIColor clearColor];
        _subtitleLabel.font = TGSystemFontOfSize(13.0f);
        [self addSubview:_subtitleLabel];

        _checkView = [[UIImageView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 14.0f, 11.0f)];
        [self addSubview:_checkView];
    }
    return self;
}

- (void)setPresentation:(TGPresentation *)presentation
{
    [super setPresentation:presentation];

    _titleLabel.textColor = presentation.pallete.collectionMenuTextColor;
    _subtitleLabel.textColor = presentation.pallete.collectionMenuVariantColor;
    _checkView.image = presentation.images.collectionMenuCheckImage;
}

- (void)setIconImage:(UIImage *)image
{
    _iconView.image = image;
}

- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle
{
    _titleLabel.text = title;
    _subtitleLabel.text = subtitle;
    [self setNeedsLayout];
}

- (void)setIsChecked:(bool)isChecked
{
    _checkView.hidden = !isChecked;
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGRect bounds = self.bounds;
    CGRect classicFrame = [self classicIOS6GroupedFrame];
    CGFloat left = 0.0f;
    CGFloat right = 0.0f;
    if ([TGPresentation classicThemeStyle])
    {
        left = classicFrame.origin.x + 15.0f;
        right = CGRectGetMaxX(classicFrame);
    }
    else
    {
        UIEdgeInsets safeAreaInset = self.safeAreaInset;
        left = safeAreaInset.left + 15.0f;
        right = bounds.size.width - safeAreaInset.right;
    }

    CGFloat iconSize = 24.0f;
    _iconView.frame = CGRectMake(left, floorf((bounds.size.height - iconSize) / 2.0f), iconSize, iconSize);

    right -= 15.0f;
    CGSize checkSize = _checkView.frame.size;
    _checkView.frame = CGRectMake(right - checkSize.width, floorf((bounds.size.height - checkSize.height) / 2.0f), checkSize.width, checkSize.height);

    CGFloat textX = left + iconSize + 15.0f;
    CGFloat textWidth = MAX(0.0f, (right - 10.0f) - textX);
    CGFloat textY = floorf(bounds.size.height / 2.0f);
    _titleLabel.frame = CGRectMake(textX, textY - 22.0f, textWidth, 22.0f);
    _subtitleLabel.frame = CGRectMake(textX, textY + 1.0f, textWidth, 18.0f);
}

@end
