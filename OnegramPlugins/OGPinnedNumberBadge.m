#import "OGPinnedNumberBadge.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>
#import "../OnegramPlatform/OGPlatformUIKit.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGColor.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGFont.h"

@implementation OGPinnedNumberBadge
{
    UILabel *_numberLabel;
}

- (instancetype)initWithNumber:(int)number minimumScale:(float)minimumScale
{
    self = [super initWithFrame:CGRectZero];
    if (self != nil)
    {
        self.userInteractionEnabled = false;
        self.backgroundColor = TGAccentColor();

        UIFont *font = TGMediumSystemFontOfSize(12.0f);
        UILabel *label = [[UILabel alloc] init];
        label.backgroundColor = [UIColor clearColor];
        label.font = font;
        label.textColor = [UIColor whiteColor];
        label.textAlignment = NSTextAlignmentCenter;
        label.text = [NSString stringWithFormat:@"%d", number];
        label.adjustsFontSizeToFitWidth = true;
        if ([label respondsToSelector:@selector(setMinimumScaleFactor:)])
            OGPlatformSetLabelMinimumScaleFactor(label, minimumScale);
        else
            label.minimumFontSize = font.pointSize * minimumScale;

        _numberLabel = label;
        [self addSubview:label];
    }
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    self.layer.cornerRadius = self.bounds.size.height * 0.5f;
    _numberLabel.frame = self.bounds;
}

@end

#endif
