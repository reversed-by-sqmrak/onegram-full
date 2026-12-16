#import "TGVoiceChatInviteCell.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

@interface TGVoiceChatInviteCell () {
    UIImageView *_iconView;
    UILabel *_titleLabel;
    UIView *_separatorView;
}

@end

static UIImage *TGVoiceChatInviteIcon(UIColor *color)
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

@implementation TGVoiceChatInviteCell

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

        _iconView = [[UIImageView alloc] initWithImage:TGVoiceChatInviteIcon([UIColor whiteColor])];
        [self.contentView addSubview:_iconView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.textColor = [UIColor whiteColor];
        _titleLabel.font = TGSystemFontOfSize(17.0f);
        _titleLabel.text = TGLocalized(@"VoiceChat.InviteMember");
        [self.contentView addSubview:_titleLabel];

        _separatorView = [[UIView alloc] init];
        _separatorView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.08f];
        [self.contentView addSubview:_separatorView];
    }
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGRect bounds = self.contentView.bounds;
    CGRect iconBounds = _iconView.bounds;
    CGFloat iconX = floorf((40.0f - iconBounds.size.width) * 0.5f) + 8.0f;
    CGFloat iconY = floorf((bounds.size.height - iconBounds.size.height) * 0.5f);
    _iconView.frame = CGRectMake(iconX, iconY, iconBounds.size.width, iconBounds.size.height);

    CGSize titleSize = [_titleLabel sizeThatFits:CGSizeMake(bounds.size.width - 58.0f, FLT_MAX)];
    titleSize.width = ceilf(titleSize.width);
    titleSize.height = ceilf(titleSize.height);
    _titleLabel.frame = CGRectMake(56.0f, floorf((bounds.size.height - titleSize.height) * 0.5f), titleSize.width, titleSize.height);

    CGFloat pixel = TGScreenPixel;
    _separatorView.frame = CGRectMake(56.0f, bounds.size.height - pixel, bounds.size.width - 58.0f, pixel);
}

@end
