#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

#import "OGPluginCanvasPad.h"

@interface OGPluginCanvasController : UIViewController
{
    UIView *_ownerPanel;
    NSData *_guideSource;
    UILabel *_ownerLabel;
    UIButton *_overlayButton;
    unsigned int _guideGeneration;
    NSDictionary *_texts;
    NSString *_identifier;
    unsigned int _guideCachedSide;
    UIView *_customSwatches;
    int _ownerID;
    NSArray *_labels;
    NSDictionary *_guideCache;
    NSMutableArray *_savedColors;
    UIButton *_ownerBlock;
    int _paletteAlertSlot;
    UIScrollView *_guideSwatches;
    UIView *_toolbar;
    UIScrollView *_swatches;
    unsigned int _guideCachedColors;
    UIButton *_guideToggle;
    char _ownerBlocked;
    char _guideExpanded;
    UIButton *_shopButton;
    NSArray *_guidePalette;
    float _guideOpacity;
    UILabel *_statusLabel;
    OGPluginCanvasPad *_pad;
}

@property (nonatomic, strong) OGPluginCanvasPad *pad;
@property (nonatomic, strong) NSArray *labels;
@property (nonatomic, copy) NSDictionary *texts;
@property (nonatomic, strong) UIView *toolbar;
@property (nonatomic, strong) UIScrollView *swatches;
@property (nonatomic, strong) UIView *customSwatches;
@property (nonatomic, strong) NSMutableArray *savedColors;
@property (nonatomic, strong) UIScrollView *guideSwatches;
@property (nonatomic, strong) UIButton *guideToggle;
@property (nonatomic, strong) NSArray *guidePalette;
@property (nonatomic) char guideExpanded;
@property (nonatomic) float guideOpacity;
@property (nonatomic) unsigned int guideGeneration;
@property (nonatomic, strong) NSData *guideSource;
@property (nonatomic, strong) NSDictionary *guideCache;
@property (nonatomic) unsigned int guideCachedSide;
@property (nonatomic) unsigned int guideCachedColors;
@property (nonatomic) int paletteAlertSlot;
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *shopButton;
@property (nonatomic, strong) UIButton *overlayButton;
@property (nonatomic, strong) UIView *ownerPanel;
@property (nonatomic, strong) UILabel *ownerLabel;
@property (nonatomic, strong) UIButton *ownerBlock;
@property (nonatomic) int ownerID;
@property (nonatomic) char ownerBlocked;

- (void)loadView;
- (void)viewDidLayoutSubviews;
- (void)refreshSwatches;
- (void)selectColor:(id)sender;
- (void)selectSavedColor:(id)sender;
- (int)firstEmptyColor;
- (void)useCustomColor:(unsigned int)color;
- (void)editSavedColor:(UILongPressGestureRecognizer *)gesture;
- (id)text:(NSString *)key fallback:(NSString *)fallback;
- (void)showColorEditor:(int)slot;
- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(int)buttonIndex;
- (void)viewDidLoad;
- (void)toggleGuide;
- (void)canvasPadChanged:(OGPluginCanvasPad *)pad;
- (void)canvasPadPickedColor:(OGPluginCanvasPad *)pad;
- (void)selectGuideColor:(id)sender;
- (void)refreshGuidePalette;
- (void)openShop;
- (void)openOverlay;
- (void)blockOwner;
- (void)showOwner:(id)owner;
- (void)updateStatus:(id)status;
- (void)replaceSavedPalette:(NSArray *)colors;
- (void)selectTool:(id)sender;
- (void)dismissCanvas;
- (void)replacePixels:(NSData *)data;
- (void)replaceViewport:(NSDictionary *)viewport;
- (void)replaceGuide:(NSDictionary *)guide;

@end

#endif
