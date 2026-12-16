#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@protocol OGPluginGraphEvents <NSObject>

@optional

- (void)graphEvents:(NSArray *)events;

@end

@interface OGPluginGraphCanvas : UIView
{
    NSArray *_nodes;
    NSArray *_wires;
    NSMutableArray *_events;
    NSMutableSet *_selected;
    NSMutableDictionary *_positions;
    NSMutableDictionary *_nodeIndex;
    CGPoint _offset;
    float _zoom;
    CGPoint _start;
    CGPoint _last;
    float _startDistance;
    float _startZoom;
    int _dragId;
    int _knobIndex;
    int _linkSource;
    int _linkOutput;
    CGPoint _linkEnd;
    char _linking;
    char _panning;
    char _pinching;
    char _knobDragging;
    char _textEditing;
    char _foldTapped;
    char _selectionTriggered;
    int _disconnectPin;
    NSMutableSet *_dragSelection;
    UILongPressGestureRecognizer *_selectionRecognizer;
    float _originalKnob;
    __unsafe_unretained id<OGPluginGraphEvents> _eventTarget;
}

@property (nonatomic, assign) id<OGPluginGraphEvents> eventTarget;

- (instancetype)initWithFrame:(CGRect)frame;
- (void)setGraph:(id)graph;
- (void)resetViewport;
- (void)longSelect:(UILongPressGestureRecognizer *)gesture;
- (id)nodeForId:(id)nodeId;
- (CGPoint)world:(CGPoint)point;
- (float)heightFor:(id)node;
- (id)nodeAt:(CGPoint)point;
- (void)emit:(id)event;
- (void)flush;
- (void)drawRect:(CGRect)rect;
- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event;
- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event;
- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event;
- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event;

@end

#endif
