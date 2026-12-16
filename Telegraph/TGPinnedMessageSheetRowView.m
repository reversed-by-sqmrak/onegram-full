#import "TGPinnedMessageSheetRowView.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#if __has_include("OGPinnedNumberBadge.h")
#import "OGPinnedNumberBadge.h"
#else
@interface OGPinnedNumberBadge : UIView
- (instancetype)initWithNumber:(int)number minimumScale:(CGFloat)minimumScale;
@end
#endif

#if __has_include("OGPinnedChevronView.h")
#import "OGPinnedChevronView.h"
#else
@interface OGPinnedChevronView : UIView
@property (nonatomic, strong) UIColor *strokeColor;
@end
#endif

@interface TGPinnedMessageSheetRowView ()
{
    OGPinnedNumberBadge *_numberBadge;
    UILabel *_snippetLabel;
    OGPinnedChevronView *_chevronView;
    UIView *_separatorLine;
}
@end

@implementation TGPinnedMessageSheetRowView

- (instancetype)initWithSnippet:(NSString *)snippet number:(NSUInteger)number selectionHandler:(void (^)(void))selectionHandler
{
    self = [super initWithTitle:@"" type:TGMenuSheetButtonTypeDefault action:selectionHandler];
    if (self != nil)
    {
        _button.titleLabel.adjustsFontSizeToFitWidth = false;
        _button.accessibilityLabel = snippet;
        
        _numberBadge = [[OGPinnedNumberBadge alloc] initWithNumber:(int)number minimumScale:0.65f];
        
        UIFont *font = TGSystemFontOfSize(15.5f);
        UIColor *color = [[UIColor alloc] initWithRed:0.13333334f green:0.13333334f blue:0.13333334f alpha:1.0f];
        _snippetLabel = [[UILabel alloc] init];
        _snippetLabel.backgroundColor = [UIColor clearColor];
        _snippetLabel.font = font;
        _snippetLabel.textColor = color;
        _snippetLabel.userInteractionEnabled = false;
        _snippetLabel.numberOfLines = 2;
        _snippetLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _snippetLabel.text = snippet;
        
        _chevronView = [[OGPinnedChevronView alloc] init];
        _separatorLine = [[UIView alloc] init];
        _separatorLine.backgroundColor = [[UIColor alloc] initWithRed:0.8509804f green:0.8509804f blue:0.8509804f alpha:1.0f];
        _separatorLine.userInteractionEnabled = false;
        
        [self addSubview:_numberBadge];
        [self addSubview:_snippetLabel];
        [self addSubview:_chevronView];
        [self addSubview:_separatorLine];
    }
    return self;
}

- (CGFloat)preferredHeightForWidth:(CGFloat)width screenHeight:(CGFloat)screenHeight
{
    return 64.0f;
}

- (bool)requiresDivider
{
    return false;
}

- (void)setDark
{
    [super setDark];
    
    _snippetLabel.textColor = [UIColor whiteColor];
    _separatorLine.backgroundColor = [[UIColor alloc] initWithRed:0.21960784f green:0.21960784f blue:0.21960784f alpha:1.0f];
    _chevronView.strokeColor = [[UIColor alloc] initWithRed:0.4f green:0.4f blue:0.4f alpha:1.0f];
}

- (void)setPallete:(TGMenuSheetPallete *)pallete
{
    [super setPallete:pallete];
    
    _snippetLabel.textColor = pallete.textColor;
    _numberBadge.backgroundColor = pallete.accentColor;
    _separatorLine.backgroundColor = pallete.separatorColor;
    _chevronView.strokeColor = pallete.secondaryTextColor;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    
    CGFloat width = self.bounds.size.width;
    CGFloat height = self.bounds.size.height;
    _numberBadge.frame = CGRectMake(14.0f, floorf((height - 28.0f) * 0.5f), 28.0f, 28.0f);
    _snippetLabel.frame = CGRectMake(54.0f, 8.0f, width - 88.0f, height - 16.0f);
    _chevronView.frame = CGRectMake(width - 21.0f, floorf((height - 14.0f) * 0.5f), 8.0f, 14.0f);
    _separatorLine.frame = CGRectMake(54.0f, height - TGScreenPixel, width - 54.0f, TGScreenPixel);
}

@end
