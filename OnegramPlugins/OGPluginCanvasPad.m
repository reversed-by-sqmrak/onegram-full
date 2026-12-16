#import "OGPluginCanvasPad.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>
#include <stdlib.h>

#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

static NSString *OGCanvasPadIdentifier(OGPluginCanvasPad *pad)
{
    return pad.identifier != nil ? pad.identifier : @"";
}

static unsigned int OGCanvasPadColor(OGPluginCanvasPad *pad)
{
    if (pad.sampledActive)
        return pad.sampled;
    int color = pad.color;
    NSArray *palette = pad.palette;
    if (color >= 0 && color < (int)[palette count])
        return [[palette objectAtIndexedSubscript:color] unsignedIntValue];
    return 0xFF000000;
}

static void OGCanvasPadTrimHistory(NSMutableArray *array)
{
    if ([array count] >= 9)
        [array removeObjectAtIndex:0];
}

@implementation OGPluginCanvasPad

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        [self setBackgroundColor:[UIColor colorWithWhite:0.3 alpha:1.0]];
        [self setMultipleTouchEnabled:YES];
        [self setContentMode:UIViewContentModeRedraw];
        self->_zoom = 1.0f;
        self->_history = [NSMutableArray array];
        self->_redoHistory = [NSMutableArray array];
        UIPinchGestureRecognizer *pinch = [[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(pinch:)];
        [pinch setDelegate:(id)self];
        [self addGestureRecognizer:pinch];
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)];
        [pan setMinimumNumberOfTouches:2];
        [pan setMaximumNumberOfTouches:2];
        [pan setDelegate:(id)self];
        [self addGestureRecognizer:pan];
        UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(hold:)];
        [hold setMinimumPressDuration:0.55];
        [hold setDelegate:(id)self];
        [self addGestureRecognizer:hold];
    }
    return self;
}

- (void)dealloc
{
    if (self->_cachedImage != NULL)
        CGImageRelease(self->_cachedImage);
    free(self->_pixels);
    free(self->_dirty);
}

- (void)setSide:(unsigned int)side
{
    if (side < 4 || side > 384 || self->_side == side)
        return;
    size_t count = (size_t)side * (size_t)side;
    unsigned int *pixels = calloc(count, sizeof(unsigned int));
    char *dirty = calloc(count, sizeof(char));
    if (pixels == NULL || dirty == NULL)
    {
        free(pixels);
        free(dirty);
        return;
    }
    free(self->_pixels);
    if (self->_cachedImage != NULL)
    {
        CGImageRelease(self->_cachedImage);
        self->_cachedImage = NULL;
    }
    free(self->_dirty);
    self->_pixels = pixels;
    self->_dirty = dirty;
    self->_dirtyCount = 0;
    self->_side = side;
    [self->_history removeAllObjects];
    [self->_redoHistory removeAllObjects];
    [self setNeedsDisplay];
}

- (void)loadPixels:(NSData *)data
{
    if (self->_pixels == NULL)
        return;
    if (![data isKindOfClass:[NSData class]])
        return;
    if ([data length] != (NSUInteger)(4 * self->_side * self->_side))
        return;
    memcpy(self->_pixels, [data bytes], [data length]);
    if (self->_cachedImage != NULL)
    {
        CGImageRelease(self->_cachedImage);
        self->_cachedImage = NULL;
    }
    [self->_history removeAllObjects];
    [self->_redoHistory removeAllObjects];
    memset(self->_dirty, 0, self->_side * self->_side);
    self->_dirtyCount = 0;
    id<OGPluginCanvasPadDelegate> delegate = [self canvasDelegate];
    [delegate canvasPadChanged:self];
    [self setNeedsDisplay];
}

- (float)cellSize
{
    CGRect bounds = self.bounds;
    CGFloat minimum = MIN(bounds.size.width, bounds.size.height);
    CGFloat divisor = self->_side > 1 ? (CGFloat)self->_side : 1.0f;
    float size = (float)(minimum / divisor * self->_zoom);
    return size > 1.0f ? size : 1.0f;
}

- (CGPoint)cellAt:(CGPoint)point
{
    float size = [self cellSize];
    float grid = size * (float)self->_side;
    CGRect bounds = self.bounds;
    float originX = (bounds.size.width - grid) * 0.5f + self->_offset.x;
    float originY = (bounds.size.height - grid) * 0.5f + self->_offset.y;
    return CGPointMake(floorf((point.x - originX) / size), floorf((point.y - originY) / size));
}

- (void)drawRect:(CGRect)rect
{
    if (self->_pixels == NULL || self->_side == 0)
        return;
    CGContextRef context = UIGraphicsGetCurrentContext();
    float size = [self cellSize];
    float grid = size * (float)self->_side;
    CGRect bounds = self.bounds;
    float originX = (bounds.size.width - grid) * 0.5f + self->_offset.x;
    float originY = (bounds.size.height - grid) * 0.5f + self->_offset.y;
    CGRect canvas = CGRectMake(originX, originY, grid, grid);
    CGContextSetRGBFillColor(context, 1.0, 1.0, 1.0, 1.0);
    CGContextFillRect(context, canvas);
    if (self->_cachedImage == NULL)
    {
        CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
        CGContextRef bitmap = CGBitmapContextCreate(self->_pixels, self->_side, self->_side, 8, 4 * self->_side, colorSpace, kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst);
        CGColorSpaceRelease(colorSpace);
        if (bitmap != NULL)
        {
            self->_cachedImage = CGBitmapContextCreateImage(bitmap);
            CGContextRelease(bitmap);
        }
    }
    if (self->_cachedImage != NULL)
    {
        CGContextSaveGState(context);
        CGContextTranslateCTM(context, 0.0, bounds.size.height);
        CGContextScaleCTM(context, 1.0, -1.0);
        CGContextSetInterpolationQuality(context, kCGInterpolationNone);
        CGRect image = CGRectMake(originX, bounds.size.height - CGRectGetMaxY(canvas), grid, grid);
        CGContextDrawImage(context, image, self->_cachedImage);
        CGContextRestoreGState(context);
    }
    UIImage *guide = [self guide];
    float guideAlpha = [self guideAlpha];
    if (guide != nil && guideAlpha > 0.0f)
    {
        CGContextSaveGState(context);
        CGContextClipToRect(context, canvas);
        CGContextSetAlpha(context, guideAlpha);
        CGContextSetInterpolationQuality(context, kCGInterpolationNone);
        CGRect guideRect = CGRectMake(originX + size * self->_guideX, originY + size * self->_guideY, size * self->_guideWidth, size * self->_guideHeight);
        [guide drawInRect:guideRect];
        CGContextRestoreGState(context);
    }
    NSArray *ownedCells = [self ownedCells];
    if ([ownedCells count] != 0)
    {
        CGContextSaveGState(context);
        CGContextClipToRect(context, canvas);
        CGContextSetRGBFillColor(context, 0.18f, 0.62f, 1.0f, 0.34f);
        for (id item in ownedCells)
        {
            if (![item isKindOfClass:[NSArray class]] || [item count] < 2)
                continue;
            int x = [[item objectAtIndexedSubscript:0] intValue];
            int y = [[item objectAtIndexedSubscript:1] intValue];
            if (x < 0 || y < 0 || x >= (int)self->_side || y >= (int)self->_side)
                continue;
            CGContextFillRect(context, CGRectMake(originX + size * x, originY + size * y, size, size));
        }
        CGContextRestoreGState(context);
    }
    if (size >= 9.0f)
    {
        CGContextSaveGState(context);
        CGRect clipped = CGRectIntersection(canvas, bounds);
        CGContextClipToRect(context, clipped);
        CGContextSetLineWidth(context, 0.5f);
        CGContextSetRGBStrokeColor(context, 0.0, 0.0, 0.0, 0.18f);
        for (unsigned int index = 0; index <= self->_side; index++)
        {
            float offset = size * (float)index;
            float x = originX + offset;
            CGContextMoveToPoint(context, x, originY);
            CGContextAddLineToPoint(context, x, CGRectGetMaxY(canvas));
            float y = originY + offset;
            CGContextMoveToPoint(context, originX, y);
            CGContextAddLineToPoint(context, CGRectGetMaxX(canvas), y);
        }
        CGContextStrokePath(context);
        CGContextRestoreGState(context);
    }
}

- (void)pinch:(UIPinchGestureRecognizer *)gesture
{
    UIGestureRecognizerState state = [gesture state];
    if (state == UIGestureRecognizerStateBegan || state == UIGestureRecognizerStateChanged)
    {
        CGFloat scale = [gesture scale];
        CGFloat zoom = MIN(24.0, MAX(0.5, (CGFloat)self->_zoom * scale));
        CGPoint location = [gesture locationInView:self];
        CGRect bounds = self.bounds;
        CGFloat ratio = zoom / self->_zoom;
        self->_offset.x = self->_offset.x + (1.0 - ratio) * (location.x - (bounds.size.width * 0.5 + self->_offset.x));
        self->_offset.y = self->_offset.y + (1.0 - ratio) * (location.y - (bounds.size.height * 0.5 + self->_offset.y));
        self->_zoom = (float)zoom;
        [gesture setScale:1.0];
        [self setNeedsDisplay];
    }
    if (state == UIGestureRecognizerStateEnded)
    {
        CGPoint location = [gesture locationInView:self];
        CGPoint cell = [self cellAt:location];
        CGRect bounds = self.bounds;
        CGFloat minimum = MIN(bounds.size.width, bounds.size.height);
        CGFloat zoom = self->_zoom > 0.5f ? self->_zoom : 0.5f;
        long side = lround((double)self->_side / zoom);
        if (side > 384)
            side = 384;
        if (side <= 8)
            side = 8;
        CGFloat cellSize = minimum / (CGFloat)side;
        int originX = self->_originX + (int)lround((double)cell.x - ((double)location.x - (bounds.size.width - minimum) * 0.5) / cellSize);
        int originY = self->_originY + (int)lround((double)cell.y - ((double)location.y - (bounds.size.height - minimum) * 0.5) / cellSize);
        self->_zoom = 1.0f;
        self->_offset = CGPointZero;
        [self requestViewportX:originX y:originY side:(unsigned int)side];
    }
}

- (void)pan:(UIPanGestureRecognizer *)gesture
{
    CGPoint translation = [gesture translationInView:self];
    self->_offset.x += translation.x;
    self->_offset.y += translation.y;
    [gesture setTranslation:CGPointZero inView:self];
    [self setNeedsDisplay];
    if ([gesture state] == UIGestureRecognizerStateEnded)
        [self finishPanning];
}

- (void)requestViewportX:(int)x y:(int)y side:(unsigned int)side
{
    if (self->_side == side && self->_originX == x && self->_originY == y)
        return;
    [self commitChanges];
    NSDictionary *event = @{
        @"id": OGCanvasPadIdentifier(self),
        @"viewport": @[@(x), @(y), @(side)]
    };
    OGPluginUIEmitCanvasEvent(event);
}

- (void)finishPanning
{
    CGRect bounds = self.bounds;
    CGPoint cell = [self cellAt:CGPointMake(bounds.size.width * 0.5f, bounds.size.height * 0.5f)];
    int originX = self->_originX + (int)lround((double)cell.x - (double)self->_side * 0.5);
    int originY = self->_originY + (int)lround((double)cell.y - (double)self->_side * 0.5);
    self->_offset = CGPointZero;
    [self requestViewportX:originX y:originY side:self->_side];
    [self setNeedsDisplay];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer
{
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch
{
    if ([gestureRecognizer isKindOfClass:[UILongPressGestureRecognizer class]])
        return self->_tool == 3;
    return YES;
}

- (void)hold:(UILongPressGestureRecognizer *)gesture
{
    if ([gesture state] != UIGestureRecognizerStateBegan || self->_tool != 3)
        return;
    CGPoint location = [gesture locationInView:self];
    CGPoint cell = [self cellAt:location];
    if (cell.x < 0.0f || cell.y < 0.0f || cell.x >= self->_side || cell.y >= self->_side)
        return;
    NSDictionary *event = @{
        @"id": OGCanvasPadIdentifier(self),
        @"link": @[@((int)cell.x + self->_originX), @((int)cell.y + self->_originY)]
    };
    OGPluginUIEmitCanvasEvent(event);
}

- (void)remember
{
    if (self->_pixels == NULL)
        return;
    NSData *snapshot = [NSData dataWithBytes:self->_pixels length:4 * self->_side * self->_side];
    [self->_history addObject:snapshot];
    [self->_redoHistory removeAllObjects];
    OGCanvasPadTrimHistory(self->_history);
}

- (void)putX:(int)x y:(int)y color:(unsigned int)color
{
    if (self->_pixels == NULL)
        return;
    if (x < 0 || y < 0 || x >= (int)self->_side || y >= (int)self->_side)
        return;
    int index = x + (int)self->_side * y;
    if (self->_pixels[index] == color)
        return;
    if (self->_cachedImage != NULL)
    {
        CGImageRelease(self->_cachedImage);
        self->_cachedImage = NULL;
    }
    self->_pixels[index] = color;
    if (self->_dirty[index] == 0)
    {
        self->_dirty[index] = 1;
        self->_dirtyCount++;
    }
}

- (void)drawTo:(CGPoint)point
{
    int endX = (int)point.x;
    int endY = (int)point.y;
    int startX = (int)self->_lastCell.x;
    int startY = (int)self->_lastCell.y;
    int steps = MAX(abs(endX - startX), abs(endY - startY));
    unsigned int color = OGCanvasPadColor(self);
    for (int i = 0; i <= steps; i++)
    {
        int x = endX;
        int y = endY;
        if (steps != 0)
        {
            x = (int)roundf(self->_lastCell.x + (point.x - self->_lastCell.x) * (float)i / (float)steps);
            y = (int)roundf(self->_lastCell.y + (point.y - self->_lastCell.y) * (float)i / (float)steps);
        }
        [self putX:x y:y color:color];
    }
    self->_lastCell = point;
    [self setNeedsDisplay];
}

- (void)fillAt:(CGPoint)point
{
    int startX = (int)point.x;
    int startY = (int)point.y;
    if (startX < 0 || startY < 0 || startX >= (int)self->_side || startY >= (int)self->_side)
        return;
    unsigned int color = OGCanvasPadColor(self);
    unsigned int side = self->_side;
    int start = startX + (int)side * startY;
    unsigned int original = self->_pixels[start];
    if (original == color)
        return;
    int *stack = malloc((size_t)side * (size_t)side * sizeof(int));
    if (stack == NULL)
        return;
    int count = 1;
    stack[0] = start;
    [self putX:startX y:startY color:color];
    for (int head = 0; head < count; head++)
    {
        int index = stack[head];
        int x = index % (int)side;
        int y = index / (int)side;
        int neighbors[4];
        int neighborCount = 0;
        if (x > 0)
            neighbors[neighborCount++] = index - 1;
        if (x + 1 < (int)side)
            neighbors[neighborCount++] = index + 1;
        if (y > 0)
            neighbors[neighborCount++] = index - (int)side;
        if (y + 1 < (int)side)
            neighbors[neighborCount++] = index + (int)side;
        for (int i = 0; i < neighborCount; i++)
        {
            int neighbor = neighbors[i];
            if (self->_pixels[neighbor] != original)
                continue;
            int nx = neighbor % (int)side;
            int ny = neighbor / (int)side;
            [self putX:nx y:ny color:color];
            stack[count++] = neighbor;
        }
    }
    free(stack);
    [self setNeedsDisplay];
}

- (void)commitChanges
{
    if (self->_dirtyCount == 0)
        return;
    unsigned int side = self->_side;
    if (side * side != 0)
    {
        int dots[512 * 3];
        int count = 0;
        for (unsigned int index = 0; index < side * side; index++)
        {
            if (self->_dirty[index] == 0)
                continue;
            dots[count * 3] = (int)(index % side);
            dots[count * 3 + 1] = (int)(index / side);
            dots[count * 3 + 2] = (int)self->_pixels[index];
            self->_dirty[index] = 0;
            count++;
            if (count == 512)
            {
                NSData *data = [NSData dataWithBytes:dots length:sizeof(dots)];
                NSDictionary *event = @{
                    @"id": OGCanvasPadIdentifier(self),
                    @"dots": data
                };
                OGPluginUIEmitCanvasEvent(event);
                count = 0;
            }
        }
        if (count != 0)
        {
            NSData *data = [NSData dataWithBytes:dots length:(NSUInteger)(12 * count)];
            NSDictionary *event = @{
                @"id": OGCanvasPadIdentifier(self),
                @"dots": data
            };
            OGPluginUIEmitCanvasEvent(event);
        }
    }
    self->_dirtyCount = 0;
    id<OGPluginCanvasPadDelegate> delegate = [self canvasDelegate];
    [delegate canvasPadChanged:self];
}

- (void)undo
{
    NSData *snapshot = [self->_history lastObject];
    if (snapshot == nil || [snapshot length] != (NSUInteger)(4 * self->_side * self->_side))
        return;
    [self->_redoHistory addObject:[NSData dataWithBytes:self->_pixels length:4 * self->_side * self->_side]];
    OGCanvasPadTrimHistory(self->_redoHistory);
    const unsigned int *pixels = [snapshot bytes];
    unsigned int side = self->_side;
    for (unsigned int y = 0; y < side; y++)
    {
        for (unsigned int x = 0; x < side; x++)
        {
            unsigned int index = x + y * side;
            if (self->_pixels[index] != pixels[index])
                [self putX:(int)x y:(int)y color:pixels[index]];
        }
    }
    [self->_history removeLastObject];
    [self setNeedsDisplay];
    [self commitChanges];
}

- (void)redo
{
    NSData *snapshot = [self->_redoHistory lastObject];
    if (snapshot == nil || [snapshot length] != (NSUInteger)(4 * self->_side * self->_side))
        return;
    [self->_history addObject:[NSData dataWithBytes:self->_pixels length:4 * self->_side * self->_side]];
    OGCanvasPadTrimHistory(self->_history);
    const unsigned int *pixels = [snapshot bytes];
    unsigned int side = self->_side;
    for (unsigned int y = 0; y < side; y++)
    {
        for (unsigned int x = 0; x < side; x++)
        {
            unsigned int index = x + y * side;
            if (self->_pixels[index] != pixels[index])
                [self putX:(int)x y:(int)y color:pixels[index]];
        }
    }
    [self->_redoHistory removeLastObject];
    [self setNeedsDisplay];
    [self commitChanges];
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event
{
    if ([[event allTouches] count] > 1)
        return;
    if (self->_pixels == NULL)
        return;
    UITouch *touch = [touches anyObject];
    CGPoint location = [touch locationInView:self];
    if (self->_tool == 3)
    {
        self->_moving = 1;
        self->_lastTouch = location;
        self->_handStart = location;
        self->_handMoved = 0;
        return;
    }
    CGPoint cell = [self cellAt:location];
    if (cell.x < 0.0f || cell.y < 0.0f || cell.x >= self->_side || cell.y >= self->_side)
        return;
    if (self->_tool == 2)
    {
        int x = (int)cell.x;
        int y = (int)cell.y;
        unsigned int sampled = self->_pixels[x + (int)self->_side * y];
        self->_sampled = sampled;
        self->_sampledActive = 1;
        self->_tool = 0;
        NSDictionary *event = @{
            @"id": OGCanvasPadIdentifier(self),
            @"picked": @(sampled)
        };
        OGPluginUIEmitCanvasEvent(event);
        id<OGPluginCanvasPadDelegate> delegate = [self canvasDelegate];
        [delegate canvasPadPickedColor:self];
        return;
    }
    [self remember];
    self->_drawing = 1;
    self->_lastCell = cell;
    if (self->_tool == 1)
    {
        [self fillAt:cell];
        self->_drawing = 0;
        [self commitChanges];
    }
    else
    {
        [self drawTo:cell];
    }
}

- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event
{
    if (self->_moving && [[event allTouches] count] == 1)
    {
        UITouch *touch = [touches anyObject];
        CGPoint location = [touch locationInView:self];
        if (hypot(location.x - self->_handStart.x, location.y - self->_handStart.y) > 10.0)
            self->_handMoved = 1;
        self->_offset.x += location.x - self->_lastTouch.x;
        self->_offset.y += location.y - self->_lastTouch.y;
        self->_lastTouch = location;
        [self setNeedsDisplay];
    }
    else if (self->_drawing && [[event allTouches] count] <= 1)
    {
        UITouch *touch = [touches anyObject];
        CGPoint location = [touch locationInView:self];
        CGPoint cell = [self cellAt:location];
        [self drawTo:cell];
    }
}

- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event
{
    if (self->_moving && !self->_handMoved && [[event allTouches] count] == 1)
    {
        UITouch *touch = [touches anyObject];
        CGPoint location = [touch locationInView:self];
        CGPoint cell = [self cellAt:location];
        if (cell.x >= 0.0f && cell.y >= 0.0f && cell.x < self->_side && cell.y < self->_side)
        {
            NSDictionary *event = @{
                @"id": OGCanvasPadIdentifier(self),
                @"inspect": @[@((int)cell.x + self->_originX), @((int)cell.y + self->_originY)]
            };
            OGPluginUIEmitCanvasEvent(event);
        }
    }
    if (self->_moving && self->_handMoved)
        [self finishPanning];
    self->_moving = 0;
    if (self->_drawing)
    {
        UITouch *touch = [touches anyObject];
        CGPoint location = [touch locationInView:self];
        CGPoint cell = [self cellAt:location];
        [self drawTo:cell];
        self->_drawing = 0;
        [self commitChanges];
    }
}

- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event
{
    self->_moving = 0;
    if (self->_drawing)
    {
        self->_drawing = 0;
        [self commitChanges];
    }
}

@end

#endif
