#import "OGProfileSectionPanel.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

@implementation OGProfileSectionPanel

- (void)layoutSubviews
{
    [super layoutSubviews];

    CAShapeLayer *mask = (CAShapeLayer *)self.layer.mask;
    if (![mask isKindOfClass:[CAShapeLayer class]])
    {
        mask = [CAShapeLayer layer];
        self.layer.mask = mask;
    }
    mask.frame = self.bounds;

    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:self.bounds byRoundingCorners:self.corners cornerRadii:CGSizeMake(self.radius, self.radius)];
    mask.path = path.CGPath;
}

@end

#endif
