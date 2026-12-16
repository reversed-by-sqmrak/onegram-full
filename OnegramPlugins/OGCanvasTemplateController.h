#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGCanvasTemplateController : UIViewController
{
    NSString *_identifier;
    NSArray *_actions;
    UIView *_buttons;
    unsigned int _colors;
    UILabel *_summary;
    NSString *_details;
    UILabel *_heading;
    UIImageView *_preview;
    unsigned int _side;
    NSData *_imageData;
    NSString *_templateName;
}

@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *templateName;
@property (nonatomic, copy) NSString *details;
@property (nonatomic, strong) NSData *imageData;
@property (nonatomic, strong) NSArray *actions;
@property (nonatomic, strong) UIImageView *preview;
@property (nonatomic, strong) UILabel *heading;
@property (nonatomic, strong) UILabel *summary;
@property (nonatomic, strong) UIView *buttons;
@property (nonatomic) unsigned int side;
@property (nonatomic) unsigned int colors;

- (void)loadView;
- (void)viewDidLayoutSubviews;
- (void)viewDidLoad;
- (void)performAction:(id)sender;
- (void)dismissCanvas;

@end

#endif
