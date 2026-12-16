#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGSDKInputHolder : NSObject
{
    __weak UIView *_panel;
    bool _adjusted;
    CGRect _appliedFrame;
    CGRect _sourceFrame;
    __weak UIViewController *_controller;
    NSMutableArray *_buttons;
}

@property (nonatomic, weak) UIViewController *controller;
@property (nonatomic, weak) UIView *panel;
@property (nonatomic, strong) NSMutableArray *buttons;
@property (nonatomic) CGRect sourceFrame;
@property (nonatomic) CGRect appliedFrame;
@property (nonatomic) bool adjusted;

- (void)clicked:(id)sender;

@end

#endif
