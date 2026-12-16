#import "TGPeerColorPickerCollectionItemView.h"

#import "TGPeerColorOption.h"
#import "TGPeerColorPickerCanvas.h"
#import "TGPresentation.h"

@interface TGPeerColorPickerCollectionItemView ()
{
    TGPeerColorPickerCanvas *_canvas;
}
@end

@implementation TGPeerColorPickerCollectionItemView

+ (CGFloat)heightForOptionCount:(NSUInteger)optionCount width:(CGFloat)width
{
    CGFloat classicInset = [TGPresentation classicThemeStyle] ? 20.0f : 0.0f;
    int rows = (int)floorf((width - classicInset - 22.0f) / 48.0f);
    if (rows <= 1)
        rows = 1;
    int columns = (int)((optionCount + (NSUInteger)rows - 1) / (NSUInteger)rows);
    if (columns <= 1)
        columns = 1;
    return columns * 40.0f + 24.0f + (columns - 1) * 10.0f;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        _canvas = [[TGPeerColorPickerCanvas alloc] initWithFrame:self.bounds];
        [self.contentView addSubview:_canvas];
        
        UITapGestureRecognizer *tapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapGesture:)];
        [_canvas addGestureRecognizer:tapGesture];
    }
    return self;
}

- (void)setPresentation:(TGPresentation *)presentation
{
    [super setPresentation:presentation];
    
    TGPresentationPallete *pallete = presentation.pallete;
    _canvas.dark = pallete.isDark;
    _canvas.backgroundFillColor = pallete.collectionMenuCellBackgroundColor;
    [_canvas setNeedsDisplay];
}

- (void)setOptions:(NSArray *)options selectedColorId:(int)selectedColorId currentLevel:(int)currentLevel broadcast:(bool)broadcast
{
    _canvas.options = options;
    _canvas.selectedColorId = selectedColorId;
    _canvas.currentLevel = currentLevel;
    _canvas.broadcast = broadcast;
    [_canvas setNeedsDisplay];
}

- (void)tapGesture:(UITapGestureRecognizer *)gesture
{
    if (gesture.state == UIGestureRecognizerStateEnded)
    {
        CGPoint point = [gesture locationInView:_canvas];
        NSArray *options = _canvas.options;
        for (NSUInteger index = 0; index < options.count; index++)
        {
            CGRect frame = [_canvas frameForIndex:index];
            if (CGRectContainsPoint(CGRectInset(frame, -4.0f, -4.0f), point))
            {
                if (_optionSelected != nil)
                    _optionSelected(options[index]);
                break;
            }
        }
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    
    CGFloat classicInset = [TGPresentation classicThemeStyle] ? 10.0f : 0.0f;
    UIEdgeInsets safeAreaInset = self.safeAreaInset;
    CGRect bounds = self.bounds;
    CGRect canvasFrame = CGRectMake(classicInset + safeAreaInset.left, 0.0f, bounds.size.width - classicInset * 2.0f - safeAreaInset.left - safeAreaInset.right, bounds.size.height);
    if (CGRectGetWidth(_canvas.frame) != CGRectGetWidth(canvasFrame) || CGRectGetHeight(_canvas.frame) != CGRectGetHeight(canvasFrame))
        [_canvas setNeedsDisplay];
    _canvas.frame = canvasFrame;
}

@end
