#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginUIPresentedScene : UIView
{
    NSString *_identifier;
    char _dismissible;
    UIView *_scene;
}

@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) UIView *scene;
@property (nonatomic) char dismissible;

- (instancetype)initWithDescription:(id)description identifier:(NSString *)identifier hint:(NSString *)hint;
- (void)layoutSubviews;
- (void)tapped:(UITapGestureRecognizer *)gesture;
- (void)close;
- (void)removeFromSuperview;

@end

#endif
