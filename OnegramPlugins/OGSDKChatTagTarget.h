#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGSDKChatTagTarget : NSObject
{
    NSNumber *_generation;
    __weak UIView *_cell;
    char _dialog;
    int _messageId;
    __weak UIViewController *_controller;
    NSDictionary *_tag;
}

@property (nonatomic, weak) UIView *cell;
@property (nonatomic, weak) UIViewController *controller;
@property (nonatomic, copy) NSDictionary *tag;
@property (nonatomic, strong) NSNumber *generation;
@property (nonatomic) int messageId;
@property (nonatomic) char dialog;

- (void)pressed:(id)sender;

@end

#endif
