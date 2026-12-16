#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

#import "OGPluginChatListLoadPanel.h"

@interface OGPluginUIChatListSurfaceHost : NSObject
{
    UIButton *_bellButton;
    char _visible;
    __weak UIViewController *_controller;
    UIBarButtonItem *_headerItem;
    NSString *_bellDock;
    NSString *_bellIdentifier;
    CGRect _pillDragFrame;
    NSString *_loadIdentifier;
    __weak UITableView *_tableView;
    OGPluginChatListLoadPanel *_loadPanel;
}

@property (nonatomic, weak) UIViewController *controller;
@property (nonatomic, weak) UITableView *tableView;
@property (nonatomic, strong) UIBarButtonItem *headerItem;
@property (nonatomic, strong) UIButton *bellButton;
@property (nonatomic, copy) NSString *bellIdentifier;
@property (nonatomic, copy) NSString *bellDock;
@property (nonatomic, strong) OGPluginChatListLoadPanel *loadPanel;
@property (nonatomic, copy) NSString *loadIdentifier;
@property (nonatomic) CGRect pillDragFrame;
@property (nonatomic) char visible;

- (void)refreshLoad;
- (void)activate:(id)sender;
- (void)positionBell;
- (void)moveBell:(UILongPressGestureRecognizer *)gesture;
- (void)reorderPill:(UIPanGestureRecognizer *)gesture;
- (void)refresh;
- (NSArray *)rightBarItems:(NSArray *)items;
- (UIButton *)createButtonWithIdentifier:(NSString *)identifier action:(NSString *)action title:(NSString *)title;

@end

#endif
