#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@class OGPluginCanvasPad;

@protocol OGPluginCanvasPadDelegate <NSObject>

@optional

- (void)canvasPadChanged:(OGPluginCanvasPad *)pad;
- (void)canvasPadPickedColor:(OGPluginCanvasPad *)pad;

@end

@interface OGPluginCanvasPad : UIView
{
    CGImageRef _cachedImage;
    NSData *_guidePixels;
    unsigned int _dirtyCount;
    unsigned int _sampled;
    unsigned int _guideHeight;
    NSMutableArray *_redoHistory;
    int _originY;
    NSArray *_ownedCells;
    int _color;
    NSMutableArray *_history;
    char *_dirty;
    NSString *_identifier;
    unsigned int _guideWidth;
    int _originX;
    NSArray *_palette;
    CGPoint _lastTouch;
    int _tool;
    float _guideAlpha;
    unsigned int _guideSide;
    float _zoom;
    int _guideY;
    CGPoint _handStart;
    CGPoint _offset;
    int _guideX;
    char _handMoved;
    UIImage *_guide;
    char _drawing;
    char _moving;
    unsigned int _side;
    char _sampledActive;
    CGPoint _lastCell;
    unsigned int *_pixels;
    __unsafe_unretained id<OGPluginCanvasPadDelegate> _canvasDelegate;
}

@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) NSArray *palette;
@property (nonatomic) unsigned int side;
@property (nonatomic) unsigned int *pixels;
@property (nonatomic) float zoom;
@property (nonatomic) CGPoint offset;
@property (nonatomic) int tool;
@property (nonatomic) int color;
@property (nonatomic, strong) NSMutableArray *history;
@property (nonatomic, strong) NSMutableArray *redoHistory;
@property (nonatomic) char *dirty;
@property (nonatomic) unsigned int dirtyCount;
@property (nonatomic) CGPoint lastCell;
@property (nonatomic) char drawing;
@property (nonatomic) char moving;
@property (nonatomic) char handMoved;
@property (nonatomic) CGPoint handStart;
@property (nonatomic) CGPoint lastTouch;
@property (nonatomic) int originX;
@property (nonatomic) int originY;
@property (nonatomic, strong) NSArray *ownedCells;
@property (nonatomic) unsigned int sampled;
@property (nonatomic) char sampledActive;
@property (nonatomic, strong) UIImage *guide;
@property (nonatomic) int guideX;
@property (nonatomic) int guideY;
@property (nonatomic) unsigned int guideSide;
@property (nonatomic) float guideAlpha;
@property (nonatomic) unsigned int guideWidth;
@property (nonatomic) unsigned int guideHeight;
@property (nonatomic, strong) NSData *guidePixels;
@property (nonatomic, assign) id<OGPluginCanvasPadDelegate> canvasDelegate;

- (instancetype)initWithFrame:(CGRect)frame;
- (void)setSide:(unsigned int)side;
- (void)loadPixels:(NSData *)pixels;
- (float)cellSize;
- (CGPoint)cellAt:(CGPoint)point;
- (void)drawRect:(CGRect)rect;
- (void)pinch:(UIPinchGestureRecognizer *)gesture;
- (void)pan:(UIPanGestureRecognizer *)gesture;
- (void)requestViewportX:(int)x y:(int)y side:(unsigned int)side;
- (void)finishPanning;
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer;
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch;
- (void)hold:(UILongPressGestureRecognizer *)gesture;
- (void)remember;
- (void)putX:(int)x y:(int)y color:(unsigned int)color;
- (void)drawTo:(CGPoint)point;
- (void)fillAt:(CGPoint)point;
- (void)commitChanges;
- (void)undo;
- (void)redo;
- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event;
- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event;
- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event;
- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event;

@end

#endif
