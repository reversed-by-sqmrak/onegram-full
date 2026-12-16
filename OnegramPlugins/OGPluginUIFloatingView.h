#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginUIFloatingView : UIView
{
    UIView *_item;
    NSString *_identifier;
    float _side;
    float _offsetX;
    float _offsetY;
}

@property (nonatomic, strong) UIView *item;
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic) float side;
@property (nonatomic) float offsetX;
@property (nonatomic) float offsetY;

- (instancetype)initWithDescription:(id)description identifier:(NSString *)identifier size:(float)size offsetX:(float)offsetX offsetY:(float)offsetY;
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event;
- (void)layoutSubviews;
- (void)tapped:(UITapGestureRecognizer *)gesture;
- (void)panned:(UIPanGestureRecognizer *)gesture;
- (void)removeFromSuperview;

@end

#endif
