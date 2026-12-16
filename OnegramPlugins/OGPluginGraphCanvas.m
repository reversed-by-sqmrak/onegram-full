#import "OGPluginGraphCanvas.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>
#include <math.h>

@implementation OGPluginGraphCanvas

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self == nil)
        return nil;
    [self setOpaque:YES];
    [self setBackgroundColor:[UIColor colorWithRed:0.065 green:0.08 blue:0.12 alpha:1.0]];
    [self setMultipleTouchEnabled:YES];
    self->_nodes = @[];
    self->_wires = @[];
    self->_events = [NSMutableArray array];
    self->_selected = [NSMutableSet set];
    self->_positions = [NSMutableDictionary dictionary];
    self->_nodeIndex = [NSMutableDictionary dictionary];
    self->_zoom = 1.0f;
    self->_offset = CGPointMake(45.0, 45.0);
    self->_dragId = -1;
    self->_knobIndex = -1;
    self->_linkSource = -1;
    self->_disconnectPin = -1;
    self->_dragSelection = [NSMutableSet set];
    self->_selectionRecognizer = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(longSelect:)];
    [self->_selectionRecognizer setMinimumPressDuration:0.45];
    [self->_selectionRecognizer setCancelsTouchesInView:NO];
    [self addGestureRecognizer:self->_selectionRecognizer];
    return self;
}

- (void)setGraph:(id)graph
{
    if (![graph isKindOfClass:[NSDictionary class]])
        return;
    id nodes = [graph objectForKeyedSubscript:@"nodes"];
    id wires = [graph objectForKeyedSubscript:@"wires"];
    if (![nodes isKindOfClass:[NSArray class]] || ![wires isKindOfClass:[NSArray class]])
        return;
    if ([nodes count] > 512 || [wires count] > 2048)
        return;
    self->_nodes = [nodes copy];
    self->_wires = [wires copy];
    [self->_positions removeAllObjects];
    [self->_nodeIndex removeAllObjects];
    NSMutableSet *ids = [NSMutableSet set];
    for (id node in self->_nodes)
    {
        id nodeId = [node objectForKeyedSubscript:@"id"];
        if (![nodeId isKindOfClass:[NSNumber class]])
            continue;
        [ids addObject:nodeId];
        [self->_nodeIndex setObject:node forKeyedSubscript:nodeId];
        id x = [node objectForKeyedSubscript:@"x"];
        id y = [node objectForKeyedSubscript:@"y"];
        CGPoint point = CGPointMake([x doubleValue], [y doubleValue]);
        [self->_positions setObject:[NSValue valueWithCGPoint:point] forKeyedSubscript:nodeId];
    }
    [self->_selected intersectSet:ids];
    [self setNeedsDisplay];
}

- (void)resetViewport
{
    self->_zoom = 1.0f;
    self->_offset = CGPointMake(45.0, 45.0);
    [self setNeedsDisplay];
}

- (void)longSelect:(UILongPressGestureRecognizer *)gesture
{
    if ([gesture state] != UIGestureRecognizerStateBegan)
        return;
    CGPoint location = [gesture locationInView:self];
    CGPoint world = [self world:location];
    id node = [self nodeAt:world];
    if (node == nil)
        return;
    id nodeId = [node objectForKeyedSubscript:@"id"];
    if ([self->_selected containsObject:nodeId])
        [self->_selected removeObject:nodeId];
    else
        [self->_selected addObject:nodeId];
    self->_selectionTriggered = 1;
    self->_dragId = -1;
    self->_linking = 0;
    self->_knobDragging = 0;
    self->_textEditing = 0;
    self->_foldTapped = 0;
    self->_disconnectPin = -1;
    [self emit:@{@"type": @"select_many", @"ids": [self->_selected allObjects]}];
    [self setNeedsDisplay];
    [self flush];
}

- (id)nodeForId:(id)nodeId
{
    return [self->_nodeIndex objectForKeyedSubscript:nodeId];
}

- (CGPoint)world:(CGPoint)point
{
    return CGPointMake((point.x - self->_offset.x) / self->_zoom, (point.y - self->_offset.y) / self->_zoom);
}

- (float)heightFor:(id)node
{
    id knobs = [node objectForKeyedSubscript:@"knobs"];
    int inputs = (int)[[node objectForKeyedSubscript:@"inputs"] integerValue];
    int outputs = (int)[[node objectForKeyedSubscript:@"outputs"] integerValue];
    BOOL expanded = [[node objectForKeyedSubscript:@"expanded"] boolValue];
    if (inputs > 100)
        inputs = 100;
    if (outputs > 100)
        outputs = 100;
    float expandedHeight;
    if (expanded)
    {
        NSUInteger knobCount = [knobs isKindOfClass:[NSArray class]] ? [knobs count] : 0;
        expandedHeight = 456.0f;
        if (knobCount < 16)
            expandedHeight = (float)(25 * knobCount + 56);
    }
    else
    {
        expandedHeight = 54.0f;
    }
    int maximum = MAX(inputs, outputs);
    float pinHeight = 46.0f;
    if (maximum - 1 > 0)
        pinHeight = (float)(17 * (maximum - 1) + 46);
    return MAX(expandedHeight, pinHeight);
}

- (id)nodeAt:(CGPoint)point
{
    for (id node in [self->_nodes reverseObjectEnumerator])
    {
        id nodeId = [node objectForKeyedSubscript:@"id"];
        id value = [self->_positions objectForKeyedSubscript:nodeId];
        if (value == nil)
            continue;
        CGPoint position = [value CGPointValue];
        CGRect rect = CGRectMake(position.x - 8.0, position.y, 202.0, [self heightFor:node]);
        if (CGRectContainsPoint(rect, point))
            return node;
    }
    return nil;
}

- (void)emit:(id)event
{
    if ([self->_events count] <= 63)
        [self->_events addObject:event];
}

- (void)flush
{
    if ([self->_events count] == 0)
        return;
    NSArray *events = [self->_events copy];
    [self->_events removeAllObjects];
    id<OGPluginGraphEvents> target = [self eventTarget];
    if (target != nil && [target respondsToSelector:@selector(graphEvents:)])
        [target graphEvents:events];
}

- (void)drawRect:(CGRect)rect
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (context == NULL)
        return;
    CGContextSaveGState(context);
    CGContextTranslateCTM(context, self->_offset.x, self->_offset.y);
    CGContextScaleCTM(context, self->_zoom, self->_zoom);
    CGRect bounds = self.bounds;
    CGRect worldRect = CGRectMake(-self->_offset.x / self->_zoom, -self->_offset.y / self->_zoom, bounds.size.width / self->_zoom, bounds.size.height / self->_zoom);
    [[UIColor colorWithRed:0.13 green:0.17 blue:0.23 alpha:1.0] setStroke];
    CGContextSetLineWidth(context, 1.0f / self->_zoom);
    int startX = (int)floorf(worldRect.origin.x / 36.0f);
    int endX = (int)ceilf(CGRectGetMaxX(worldRect) / 36.0f);
    int startY = (int)floorf(worldRect.origin.y / 36.0f);
    int endY = (int)ceilf(CGRectGetMaxY(worldRect) / 36.0f);
    for (int index = startX; index <= endX; index++)
    {
        CGFloat x = index * 36.0f;
        CGContextMoveToPoint(context, x, CGRectGetMinY(worldRect));
        CGContextAddLineToPoint(context, x, CGRectGetMaxY(worldRect));
    }
    for (int index = startY; index <= endY; index++)
    {
        CGFloat y = index * 36.0f;
        CGContextMoveToPoint(context, CGRectGetMinX(worldRect), y);
        CGContextAddLineToPoint(context, CGRectGetMaxX(worldRect), y);
    }
    CGContextStrokePath(context);
    NSDictionary *positions = [self->_positions copy];
    for (id wire in self->_wires)
    {
        if (![wire isKindOfClass:[NSArray class]] || [wire count] != 4)
            continue;
        id fromValue = [positions objectForKeyedSubscript:[wire objectAtIndexedSubscript:0]];
        id toValue = [positions objectForKeyedSubscript:[wire objectAtIndexedSubscript:1]];
        if (fromValue == nil || toValue == nil)
            continue;
        CGPoint from = [fromValue CGPointValue];
        CGPoint to = [toValue CGPointValue];
        from.x += 186.0f;
        from.y += 17.0f * (float)[[wire objectAtIndexedSubscript:3] integerValue] + 32.0f;
        int inputIndex = (int)[[wire objectAtIndexedSubscript:2] integerValue];
        float targetOffset;
        if (inputIndex < 100)
        {
            targetOffset = 17.0f * (float)inputIndex + 32.0f;
        }
        else
        {
            id targetNode = [self nodeForId:[wire objectAtIndexedSubscript:1]];
            if (![[targetNode objectForKeyedSubscript:@"expanded"] boolValue])
                continue;
            targetOffset = 25.0f * (float)inputIndex - 2462.0f;
        }
        to.y += targetOffset;
        [[UIColor colorWithRed:0.31 green:0.77 blue:0.95 alpha:0.85] setStroke];
        CGContextSetLineWidth(context, 2.5f / self->_zoom);
        CGContextMoveToPoint(context, from.x, from.y);
        CGContextAddCurveToPoint(context, from.x + 70.0f, from.y, to.x - 70.0f, to.y, to.x, to.y);
        CGContextStrokePath(context);
    }
    if (self->_linking && self->_linkSource >= 1)
    {
        id value = [positions objectForKeyedSubscript:@(self->_linkSource)];
        CGPoint source = value != nil ? [value CGPointValue] : CGPointZero;
        source.x += 186.0f;
        source.y += 17.0f * (float)self->_linkOutput + 32.0f;
        [[UIColor colorWithRed:0.94 green:0.73 blue:0.28 alpha:1.0] setStroke];
        CGContextSetLineWidth(context, 2.0f / self->_zoom);
        CGContextMoveToPoint(context, source.x, source.y);
        CGContextAddCurveToPoint(context, source.x + 70.0f, source.y, self->_linkEnd.x - 70.0f, self->_linkEnd.y, self->_linkEnd.x, self->_linkEnd.y);
        CGContextStrokePath(context);
    }
    UIFont *boldFont = [UIFont boldSystemFontOfSize:13.0];
    UIFont *smallFont = [UIFont systemFontOfSize:11.0];
    CGRect expandedVisible = CGRectInset(worldRect, -200.0f, -200.0f);
    for (id node in self->_nodes)
    {
        id nodeId = [node objectForKeyedSubscript:@"id"];
        id value = [positions objectForKeyedSubscript:nodeId];
        if (value == nil)
            continue;
        CGPoint position = [value CGPointValue];
        float height = [self heightFor:node];
        CGRect nodeRect = CGRectMake(position.x, position.y, 186.0f, height);
        if (!CGRectIntersectsRect(nodeRect, expandedVisible))
            continue;
        BOOL selected = [self->_selected containsObject:nodeId];
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:nodeRect cornerRadius:8.0];
        [[UIColor colorWithRed:0.12 green:0.16 blue:0.22 alpha:1.0] setFill];
        [path fill];
        if (selected)
            [[UIColor colorWithRed:0.94 green:0.68 blue:0.23 alpha:1.0] setStroke];
        else
            [[UIColor colorWithRed:0.27 green:0.40 blue:0.55 alpha:1.0] setStroke];
        [path setLineWidth:selected ? 2.4f : 1.0f];
        [path stroke];
        UIBezierPath *header = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(position.x + 1.0f, position.y + 1.0f, 184.0f, 27.0f) cornerRadius:7.0];
        [[UIColor colorWithRed:0.22 green:0.33 blue:0.48 alpha:1.0] setFill];
        [header fill];
        id name = [node objectForKeyedSubscript:@"name"];
        NSString *title = [name isKindOfClass:[NSString class]] ? name : @"Node";
        [[UIColor whiteColor] set];
        [title drawAtPoint:CGPointMake(position.x + 12.0f, position.y + 6.0f) withFont:boldFont];
        BOOL expanded = [[node objectForKeyedSubscript:@"expanded"] boolValue];
        NSString *sign = expanded ? @"−" : @"+";
        [sign drawAtPoint:CGPointMake(position.x + 165.0f, position.y + 6.0f) withFont:boldFont];
        int inputs = (int)[[node objectForKeyedSubscript:@"inputs"] integerValue];
        int outputs = (int)[[node objectForKeyedSubscript:@"outputs"] integerValue];
        [[UIColor colorWithRed:0.32 green:0.72 blue:0.96 alpha:1.0] setFill];
        if (inputs >= 1)
        {
            int count = MIN(inputs, 100);
            for (int index = 0; index < count; index++)
                CGContextFillEllipseInRect(context, CGRectMake(position.x - 5.0f, position.y + 27.0f + 17.0f * index, 10.0f, 10.0f));
        }
        [[UIColor colorWithRed:0.32 green:0.72 blue:0.96 alpha:1.0] setFill];
        if (outputs >= 1)
        {
            int count = MIN(outputs, 100);
            for (int index = 0; index < count; index++)
                CGContextFillEllipseInRect(context, CGRectMake(position.x + 181.0f, position.y + 27.0f + 17.0f * index, 10.0f, 10.0f));
        }
        id knobs = [node objectForKeyedSubscript:@"knobs"];
        if ([knobs isKindOfClass:[NSArray class]] && expanded)
        {
            NSUInteger count = MIN([knobs count], 16);
            for (NSUInteger index = 0; index < count; index++)
            {
                id knob = [knobs objectAtIndexedSubscript:index];
                [[UIColor colorWithRed:0.64 green:0.73 blue:0.85 alpha:1.0] set];
                id name = [knob objectForKeyedSubscript:@"name"];
                if ([name isKindOfClass:[NSString class]])
                    [name drawAtPoint:CGPointMake(position.x + 12.0f, position.y + 35.0f + 25.0f * index) withFont:smallFont];
                [[UIColor whiteColor] set];
                id value = [[knob objectForKeyedSubscript:@"value"] description];
                if ([value isKindOfClass:[NSString class]] && [value length] >= 10)
                    value = [value substringToIndex:9];
                if ([value isKindOfClass:[NSString class]])
                    [value drawAtPoint:CGPointMake(position.x + 120.0f, position.y + 35.0f + 25.0f * index) withFont:smallFont];
                [[UIColor colorWithRed:0.31 green:0.77 blue:0.95 alpha:1.0] setFill];
                CGContextFillEllipseInRect(context, CGRectMake(position.x + 3.0f, position.y + 37.0f + 25.0f * index, 5.0f, 5.0f));
            }
        }
    }
    CGContextRestoreGState(context);
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event
{
    NSArray *allTouches = [[event allTouches] allObjects];
    if ([allTouches count] >= 2)
    {
        UITouch *first = [allTouches objectAtIndexedSubscript:0];
        UITouch *second = [allTouches objectAtIndexedSubscript:1];
        CGPoint firstPoint = [first locationInView:self];
        CGPoint secondPoint = [second locationInView:self];
        self->_pinching = 1;
        self->_dragId = -1;
        self->_startDistance = (float)hypot(firstPoint.x - secondPoint.x, firstPoint.y - secondPoint.y);
        self->_startZoom = self->_zoom;
        self->_last = CGPointMake((firstPoint.x + secondPoint.x) * 0.5f, (firstPoint.y + secondPoint.y) * 0.5f);
        return;
    }
    UITouch *touch = [touches anyObject];
    CGPoint location = [touch locationInView:self];
    self->_last = location;
    self->_start = location;
    id node = [self nodeAt:[self world:location]];
    self->_dragId = -1;
    self->_knobIndex = -1;
    self->_panning = node == nil;
    self->_knobDragging = 0;
    self->_textEditing = 0;
    self->_foldTapped = 0;
    self->_selectionTriggered = 0;
    self->_disconnectPin = -1;
    self->_linking = 0;
    [self->_dragSelection removeAllObjects];
    if (node == nil)
        return;
    id nodeId = [node objectForKeyedSubscript:@"id"];
    self->_dragId = (int)[nodeId integerValue];
    id value = [self->_positions objectForKeyedSubscript:nodeId];
    CGPoint position = value != nil ? [value CGPointValue] : CGPointZero;
    CGPoint world = [self world:location];
    if (world.y < position.y + 27.0f && world.x >= position.x + 156.0f)
    {
        self->_foldTapped = 1;
    }
    else if (world.x >= position.x + 172.0f && world.y >= position.y + 24.0f)
    {
        int outputs = (int)[[node objectForKeyedSubscript:@"outputs"] integerValue];
        if (world.y <= position.y + 37.0f + 17.0f * (float)outputs)
        {
            if (outputs != 0)
            {
                self->_linkSource = self->_dragId;
                int index = (int)floorf((world.y - (position.y + 27.0f)) / 17.0f);
                if (index <= 0)
                    index = 0;
                if (index > outputs - 1)
                    index = outputs - 1;
                self->_linkOutput = index;
                self->_linking = 1;
                self->_linkEnd = world;
            }
        }
    }
    else if (world.x <= position.x + 2.0f && world.y >= position.y + 24.0f)
    {
        int inputs = (int)[[node objectForKeyedSubscript:@"inputs"] integerValue];
        if (world.y <= position.y + 39.0f + 17.0f * (float)inputs)
        {
            int index = (int)roundf((world.y - (position.y + 32.0f)) / 17.0f);
            if (index <= 0)
                index = 0;
            if (index < inputs)
                self->_disconnectPin = index;
        }
    }
    else if ([[node objectForKeyedSubscript:@"expanded"] boolValue] && world.y >= position.y + 34.0f && world.x >= position.x + 110.0f)
    {
        int index = (int)floorf((world.y - position.y - 34.0f) / 25.0f);
        id knobs = [node objectForKeyedSubscript:@"knobs"];
        if (index >= 0 && index < (int)[knobs count])
        {
            id knob = [knobs objectAtIndexedSubscript:index];
            if ([[knob objectForKeyedSubscript:@"editable"] boolValue])
            {
                self->_knobIndex = index;
                self->_textEditing = 1;
            }
            else
            {
                id knobValue = [knob objectForKeyedSubscript:@"value"];
                if ([knobValue isKindOfClass:[NSNumber class]])
                {
                    self->_knobIndex = index;
                    self->_knobDragging = 1;
                    self->_originalKnob = (float)[knobValue doubleValue];
                }
            }
        }
    }
    if ([self->_selected containsObject:nodeId])
        [self->_dragSelection unionSet:self->_selected];
    else
        [self->_dragSelection addObject:nodeId];
}

- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event
{
    if (self->_pinching)
    {
        NSArray *allTouches = [[event allTouches] allObjects];
        if ([allTouches count] < 2)
            return;
        UITouch *first = [allTouches objectAtIndexedSubscript:0];
        UITouch *second = [allTouches objectAtIndexedSubscript:1];
        CGPoint firstPoint = [first locationInView:self];
        CGPoint secondPoint = [second locationInView:self];
        double distance = hypot(firstPoint.x - secondPoint.x, firstPoint.y - secondPoint.y);
        float divisor = self->_startDistance > 1.0f ? self->_startDistance : 1.0f;
        float zoom = (float)(distance * self->_startZoom / divisor);
        if (zoom <= 0.25f)
            zoom = 0.25f;
        if (zoom > 2.5f)
            zoom = 2.5f;
        CGPoint midpoint = CGPointMake((firstPoint.x + secondPoint.x) * 0.5f, (firstPoint.y + secondPoint.y) * 0.5f);
        CGPoint world = [self world:midpoint];
        self->_zoom = zoom;
        self->_offset = CGPointMake(midpoint.x - zoom * world.x, midpoint.y - zoom * world.y);
        [self setNeedsDisplay];
        return;
    }
    UITouch *touch = [touches anyObject];
    CGPoint location = [touch locationInView:self];
    if (!self->_selectionTriggered)
    {
        if (self->_linking)
        {
            self->_linkEnd = [self world:location];
        }
        else
        {
            CGPoint delta = CGPointMake(location.x - self->_last.x, location.y - self->_last.y);
            if (self->_panning)
            {
                self->_offset.x += delta.x;
                self->_offset.y += delta.y;
            }
            else if (self->_dragId >= 1 && !self->_knobDragging && !self->_textEditing && !self->_foldTapped && self->_disconnectPin <= -1)
            {
                for (id nodeId in self->_dragSelection)
                {
                    id value = [self->_positions objectForKeyedSubscript:nodeId];
                    if (value == nil)
                        continue;
                    CGPoint position = [value CGPointValue];
                    position.x += delta.x / self->_zoom;
                    position.y += delta.y / self->_zoom;
                    [self->_positions setObject:[NSValue valueWithCGPoint:position] forKeyedSubscript:nodeId];
                }
            }
        }
        self->_last = location;
        [self setNeedsDisplay];
    }
}

- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event
{
    if (self->_selectionTriggered)
    {
        self->_selectionTriggered = 0;
        self->_dragId = -1;
        [self->_dragSelection removeAllObjects];
        return;
    }
    if (self->_pinching)
    {
        NSUInteger active = 0;
        for (UITouch *touch in [event allTouches])
        {
            if ([touch phase] != UITouchPhaseEnded && [touch phase] != UITouchPhaseCancelled)
                active++;
        }
        if (active <= 1)
        {
            self->_pinching = 0;
            [self emit:@{@"type": @"viewport", @"zoom": @(self->_zoom), @"x": @(self->_offset.x), @"y": @(self->_offset.y)}];
            [self flush];
        }
        return;
    }
    UITouch *touch = [touches anyObject];
    CGPoint location = [touch locationInView:self];
    if (self->_foldTapped)
    {
        [self emit:@{@"type": @"toggle", @"id": @(self->_dragId)}];
    }
    else if (self->_disconnectPin >= 0)
    {
        if (hypot(location.x - self->_start.x, location.y - self->_start.y) < 8.0)
            [self emit:@{@"type": @"disconnect", @"target": @(self->_dragId), @"pin": @(self->_disconnectPin)}];
    }
    else if (!self->_linking)
    {
        if (self->_textEditing)
        {
            [self emit:@{@"type": @"edit", @"id": @(self->_dragId), @"index": @(self->_knobIndex)}];
        }
        else if (self->_knobDragging)
        {
            id node = [self nodeAt:[self world:self->_start]];
            id knobs = [node objectForKeyedSubscript:@"knobs"];
            if (self->_knobIndex >= 0 && self->_knobIndex < (int)[knobs count])
            {
                id knob = [knobs objectAtIndexedSubscript:self->_knobIndex];
                double maximum = [[knob objectForKeyedSubscript:@"max"] doubleValue];
                double minimum = [[knob objectForKeyedSubscript:@"min"] doubleValue];
                double value = self->_originalKnob + (location.x - self->_start.x) / self->_zoom;
                if (value < minimum)
                    value = minimum;
                if (value > maximum)
                    value = maximum;
                [self emit:@{@"type": @"knob", @"id": @(self->_dragId), @"index": @(self->_knobIndex), @"value": @((int)round(value))}];
            }
        }
        else if (self->_dragId >= 1)
        {
            id value = [self->_positions objectForKeyedSubscript:@(self->_dragId)];
            CGPoint position = value != nil ? [value CGPointValue] : CGPointZero;
            if (hypot(location.x - self->_start.x, location.y - self->_start.y) <= 5.0)
            {
                [self->_selected removeAllObjects];
                [self->_selected addObject:@(self->_dragId)];
                [self emit:@{@"type": @"select", @"id": @(self->_dragId)}];
            }
            else if ([self->_dragSelection count] < 2)
            {
                [self emit:@{@"type": @"move", @"id": @(self->_dragId), @"x": @((int)roundf((float)position.x)), @"y": @((int)roundf((float)position.y))}];
            }
            else
            {
                NSMutableArray *positions = [NSMutableArray array];
                for (id nodeId in self->_dragSelection)
                {
                    id nodeValue = [self->_positions objectForKeyedSubscript:nodeId];
                    CGPoint nodePosition = nodeValue != nil ? [nodeValue CGPointValue] : CGPointZero;
                    [positions addObject:@{
                        @"id": nodeId,
                        @"x": @((int)roundf((float)nodePosition.x)),
                        @"y": @((int)roundf((float)nodePosition.y))
                    }];
                }
                [self emit:@{@"type": @"move_many", @"positions": positions}];
            }
        }
        else if (self->_panning)
        {
            if (hypot(location.x - self->_start.x, location.y - self->_start.y) < 5.0)
            {
                [self->_selected removeAllObjects];
                [self emit:@{@"type": @"select", @"id": @0}];
            }
            [self emit:@{@"type": @"viewport", @"zoom": @(self->_zoom), @"x": @(self->_offset.x), @"y": @(self->_offset.y)}];
        }
    }
    else
    {
        id node = [self nodeAt:[self world:location]];
        if (node != nil)
        {
            id nodeId = [node objectForKeyedSubscript:@"id"];
            if ((int)[nodeId integerValue] != self->_linkSource)
            {
                id nodeValue = [self->_positions objectForKeyedSubscript:nodeId];
                CGPoint position = nodeValue != nil ? [nodeValue CGPointValue] : CGPointZero;
                CGPoint world = [self world:location];
                float dx = (float)(world.x - position.x);
                float dy = (float)(world.y - position.y);
                int pin = -1;
                if (dx < -8.0f || dx >= 3.0f)
                {
                    if ([[node objectForKeyedSubscript:@"expanded"] boolValue] && dx < 28.0f)
                    {
                        float offset = dy - 37.0f;
                        int index = (int)roundf(offset / 25.0f);
                        id knobs = [node objectForKeyedSubscript:@"knobs"];
                        if (index >= 0 && index < (int)[knobs count] && fabsf(offset - 25.0f * (float)index) < 11.0f)
                            pin = index + 100;
                    }
                }
                else
                {
                    int inputs = (int)[[node objectForKeyedSubscript:@"inputs"] integerValue];
                    float offset = dy - 32.0f;
                    int index = (int)roundf(offset / 17.0f);
                    if (index >= 0 && index < inputs && fabsf(offset - 17.0f * (float)index) < 9.0f)
                        pin = index;
                }
                if (pin >= 0)
                    [self emit:@{@"type": @"connect", @"source": @(self->_linkSource), @"target": nodeId, @"pin": @(pin), @"output": @(self->_linkOutput)}];
            }
        }
    }
    self->_dragId = -1;
    self->_knobIndex = -1;
    self->_textEditing = 0;
    self->_foldTapped = 0;
    self->_selectionTriggered = 0;
    self->_disconnectPin = -1;
    self->_linking = 0;
    self->_panning = 0;
    [self->_dragSelection removeAllObjects];
    [self setNeedsDisplay];
    [self flush];
}

- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event
{
    self->_dragId = -1;
    self->_knobIndex = -1;
    self->_textEditing = 0;
    self->_foldTapped = 0;
    self->_selectionTriggered = 0;
    self->_disconnectPin = -1;
    self->_linking = 0;
    self->_pinching = 0;
    self->_panning = 0;
    [self->_dragSelection removeAllObjects];
    [self->_events removeAllObjects];
    [self setNeedsDisplay];
}

@end

#endif
