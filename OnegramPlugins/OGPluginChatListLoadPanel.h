#import "OGPlugins.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@class CADisplayLink;
@class OGPluginChatListLoadTicker;

@interface OGPluginChatListLoadPanel : UIView
{
    double _lastFrame;
    double _started;
    double _lastReport;
    double _total;
    double _peak;
    double _runPeak;
    unsigned int _frames;
    unsigned int _slow;
    UITextView *_body;
    CGPoint _dragOrigin;
    UILabel *_headingText;
    CADisplayLink *_link;
    CGRect _dragFrame;
    UIButton *_headingButton;
    NSArray *_buttons;
    void (^_action)(id);
    OGPluginChatListLoadTicker *_ticker;
    __weak UITableView *_trackedList;
    NSDictionary *_labels;
    NSString *_report;
    char _collapsed;
}

@property (nonatomic, strong) UILabel *headingText;
@property (nonatomic, strong) UITextView *body;
@property (nonatomic, strong) UIButton *headingButton;
@property (nonatomic, strong) NSArray *buttons;
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic, strong) OGPluginChatListLoadTicker *ticker;
@property (nonatomic, weak) UITableView *trackedList;
@property (nonatomic, copy) NSString *report;
@property (nonatomic, copy) NSDictionary *labels;
@property (nonatomic, copy) void (^action)(id);
@property (nonatomic) char collapsed;
@property (nonatomic) CGPoint dragOrigin;
@property (nonatomic) CGRect dragFrame;

- (instancetype)initWithTitle:(NSString *)title labels:(NSDictionary *)labels action:(void (^)(id))action;
- (id)label:(NSString *)key fallback:(NSString *)fallback;
- (void)updateTitle:(NSString *)title labels:(NSDictionary *)labels;
- (void)layoutSubviews;
- (void)notify:(id)event;
- (void)reset:(id)sender;
- (void)copyReport:(id)sender;
- (void)close:(id)sender;
- (void)toggle:(id)sender;
- (void)drag:(UIPanGestureRecognizer *)gesture;
- (BOOL)visibleInWindow;
- (void)setActive:(char)active tableView:(UITableView *)tableView;
- (void)sampleFrame:(CADisplayLink *)link;

@end

#endif
