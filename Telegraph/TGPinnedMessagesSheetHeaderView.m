#import "TGPinnedMessagesSheetHeaderView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#if __has_include("OGPinnedNumberBadge.h")
#import "OGPinnedNumberBadge.h"
#else
@interface OGPinnedNumberBadge : UIView
- (instancetype)initWithNumber:(int)number minimumScale:(CGFloat)minimumScale;
@end
#endif

@interface TGPinnedMessagesSheetHeaderView ()
{
    UILabel *_titleLabel;
    OGPinnedNumberBadge *_totalBadge;
    UIView *_separatorLine;
}
@end

@implementation TGPinnedMessagesSheetHeaderView

- (instancetype)initWithTotalCount:(NSUInteger)totalCount
{
    self = [super initWithType:TGMenuSheetItemTypeDefault];
    if (self != nil)
    {
        NSString *title = TGLocalized(@"Channel.AdminLogFilter.EventsPinned");
        UIFont *font = TGMediumSystemFontOfSize(17.0f);
        UIColor *color = [[UIColor alloc] initWithRed:0.13333334f green:0.13333334f blue:0.13333334f alpha:1.0f];
        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.font = font;
        _titleLabel.textColor = color;
        if ([title isEqualToString:@"Channel.AdminLogFilter.EventsPinned"])
            title = TGLocalized(@"Conversation.PinnedMessage");
        _titleLabel.text = title;
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        
        _totalBadge = [[OGPinnedNumberBadge alloc] initWithNumber:(int)totalCount minimumScale:0.7f];
        _separatorLine = [[UIView alloc] init];
        _separatorLine.backgroundColor = [[UIColor alloc] initWithRed:0.8509804f green:0.8509804f blue:0.8509804f alpha:1.0f];
        
        [self addSubview:_titleLabel];
        [self addSubview:_totalBadge];
        [self addSubview:_separatorLine];
    }
    return self;
}

- (CGFloat)preferredHeightForWidth:(CGFloat)width screenHeight:(CGFloat)screenHeight
{
    return 52.0f;
}

- (bool)requiresDivider
{
    return false;
}

- (void)setDark
{
    _titleLabel.textColor = [UIColor whiteColor];
    _separatorLine.backgroundColor = [[UIColor alloc] initWithRed:0.21960784f green:0.21960784f blue:0.21960784f alpha:1.0f];
}

- (void)setPallete:(TGMenuSheetPallete *)pallete
{
    _titleLabel.textColor = pallete.textColor;
    _totalBadge.backgroundColor = pallete.accentColor;
    _separatorLine.backgroundColor = pallete.separatorColor;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    
    CGRect bounds = self.bounds;
    CGRect rect = CGRectMake(bounds.origin.x + 16.0f, bounds.origin.y, bounds.size.width - 32.0f, bounds.size.height);
    CGRect slice;
    CGRect remainder;
    CGRectDivide(rect, &slice, &remainder, 24.0f, CGRectMaxXEdge);
    _totalBadge.frame = CGRectMake(slice.origin.x, 14.0f, 24.0f, 24.0f);
    _titleLabel.frame = CGRectMake(remainder.origin.x, 0.0f, remainder.size.width - 10.0f, bounds.size.height);
    _separatorLine.frame = CGRectMake(16.0f, bounds.size.height - TGScreenPixel, bounds.size.width - 16.0f, TGScreenPixel);
}

@end
