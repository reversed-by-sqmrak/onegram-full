#import "OGProfileActionTarget.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import "OGProfileRowItem.h"
#import "OGProfileMediaController.h"
#import "OGProfileSupport.h"

char OGProfileStateAssociationKey = 0;

static NSNumber *OGProfileBlockNumber(NSArray *frame, NSUInteger index, NSNumber *fallback)
{
    if (index >= frame.count)
        return fallback;
    id value = [frame objectAtIndexedSubscript:index];
    return [value isKindOfClass:[NSNumber class]] ? value : fallback;
}

static void OGProfileRefreshEditHighlight(id<OGProfileStateAccess> state)
{
    if (!state.editing)
        return;

    CAShapeLayer *highlight = [state editHighlight];
    UIView *container = [state cardContainer];
    if (highlight != nil && container != nil)
    {
        UIBezierPath *path = [UIBezierPath bezierPath];
        NSDictionary *style = [state style];
        id cardWidthValue = [style objectForKeyedSubscript:@"card_width"];
        float cardWidth = [cardWidthValue isKindOfClass:[NSNumber class]] ? (float)[cardWidthValue doubleValue] : 320.0f;
        float scale = 1.0f;
        if (cardWidth > 0.0f)
            scale = (float)(container.bounds.size.width / cardWidth);

        for (NSDictionary *entry in [state hitBlocks])
        {
            NSArray *frameValue = [entry objectForKeyedSubscript:@"frame"];
            if (![frameValue isKindOfClass:[NSArray class]] || frameValue.count != 4)
                continue;
            float x = (float)[OGProfileBlockNumber(frameValue, 0, @0) doubleValue] * scale;
            float y = (float)[OGProfileBlockNumber(frameValue, 1, @0) doubleValue];
            float width = (float)[OGProfileBlockNumber(frameValue, 2, @0) doubleValue] * scale;
            float height = (float)[OGProfileBlockNumber(frameValue, 3, @0) doubleValue];
            CGRect blockFrame = CGRectInset(CGRectMake(x, y, width, height), 2.0f, 2.0f);
            [path appendPath:[UIBezierPath bezierPathWithRoundedRect:blockFrame cornerRadius:8.0f]];
        }

        highlight.frame = container.bounds;
        highlight.path = path.CGPath;
    }

    for (OGProfileRowItem *row in [state installedRows])
    {
        UIView *boundView = (UIView *)[row boundView];
        if (boundView == nil)
            continue;
        id identifier = [row.rowData objectForKeyedSubscript:@"id"];
        if ([identifier isEqualToString:@"cpb_workshop_link"])
            continue;
        boundView.layer.borderWidth = 1.2f;
        boundView.layer.borderColor = [UIColor colorWithRed:0.22f green:0.62f blue:1.0f alpha:0.9f].CGColor;
        boundView.layer.cornerRadius = 7.0f;
    }
}

@implementation OGProfileActionTarget

- (NSDictionary *)entryAt:(CGPoint)point frame:(CGRect *)frame
{
    id<OGProfileStateAccess> state = OGProfileStateForController(self.controller);
    NSDictionary *style = [state style];
    id cardWidthValue = [style objectForKeyedSubscript:@"card_width"];
    float cardWidth = [cardWidthValue isKindOfClass:[NSNumber class]] ? (float)[cardWidthValue doubleValue] : 320.0f;
    float scale = 1.0f;
    if (cardWidth > 0.0f)
    {
        UIView *container = [state cardContainer];
        if (container != nil)
            scale = (float)(container.bounds.size.width / cardWidth);
    }

    for (NSDictionary *entry in [state hitBlocks])
    {
        id identifier = [entry objectForKeyedSubscript:@"id"];
        NSArray *frameValue = [entry objectForKeyedSubscript:@"frame"];
        if (![identifier isKindOfClass:[NSString class]])
            continue;
        if (![frameValue isKindOfClass:[NSArray class]] || frameValue.count != 4)
            continue;

        float x = (float)[OGProfileBlockNumber(frameValue, 0, @0) doubleValue] * scale;
        float y = (float)[OGProfileBlockNumber(frameValue, 1, @0) doubleValue];
        float width = (float)[OGProfileBlockNumber(frameValue, 2, @0) doubleValue] * scale;
        float height = (float)[OGProfileBlockNumber(frameValue, 3, @0) doubleValue];
        CGRect blockFrame = CGRectMake(x, y, width, height);
        if (CGRectContainsPoint(blockFrame, point))
        {
            if (frame != NULL)
                *frame = blockFrame;
            return entry;
        }
    }
    return nil;
}

- (void)hit:(id)recognizer name:(NSString *)name
{
    UIViewController *controller = self.controller;
    id<OGProfileStateAccess> state = OGProfileStateForController(controller);
    UIView *container = [state cardContainer];
    if (state != nil && container != nil && [state hitBlocks].count != 0)
    {
        CGPoint point = [recognizer locationInView:container];
        NSDictionary *entry = [self entryAt:point frame:NULL];
        if (entry != nil)
        {
            id identifier = [entry objectForKeyedSubscript:@"id"];
            if ([state editing])
            {
                OGPluginUIProfileEditEvent(controller, @{
                    @"target": @"blocks",
                    @"id": identifier,
                    @"gesture": name
                });
            }
            else
            {
                OGPluginUIProfileAction(controller, identifier, name, false);
                if ([name isEqualToString:@"tap"])
                {
                    id mediaPath = [entry objectForKeyedSubscript:@"media_path"];
                    id mediaFormat = [entry objectForKeyedSubscript:@"media_format"];
                    if ([mediaPath isKindOfClass:[NSString class]] && [mediaFormat isKindOfClass:[NSString class]] && controller.presentedViewController == nil)
                    {
                        OGProfileMediaController *mediaController = [[OGProfileMediaController alloc] init];
                        mediaController.mediaPath = mediaPath;
                        mediaController.mediaFormat = mediaFormat;
                        [controller presentViewController:mediaController animated:true completion:nil];
                    }
                }
            }
        }
    }
}

- (void)tap:(UITapGestureRecognizer *)recognizer
{
    if (recognizer.state == UIGestureRecognizerStateEnded)
        [self hit:recognizer name:@"tap"];
}

- (void)longPress:(UILongPressGestureRecognizer *)recognizer
{
    UIViewController *controller = self.controller;
    id<OGProfileStateAccess> state = OGProfileStateForController(controller);
    if (!state.editing)
    {
        if (recognizer.state == UIGestureRecognizerStateBegan)
            [self hit:recognizer name:@"long_press"];
        return;
    }

    UIView *container = [state cardContainer];
    CGPoint point = [recognizer locationInView:container];

    if (recognizer.state == UIGestureRecognizerStateBegan)
    {
        NSDictionary *entry = [self entryAt:point frame:&_dragFrame];
        self.dragEntry = entry;
        self.dragPoint = point;
        self.resizing = entry != nil && point.x >= CGRectGetMaxX(self.dragFrame) - 30.0f;
    }

    if (self.dragEntry == nil)
        return;

    if (recognizer.state == UIGestureRecognizerStateChanged)
    {
        CGRect frame = self.dragFrame;
        CGFloat deltaY = point.y - self.dragPoint.y;
        if (self.resizing)
            frame.size.height = MIN(1600.0f, MAX(32.0f, frame.size.height + deltaY));
        else
            frame.origin.y += deltaY;

        CAShapeLayer *highlight = [state editHighlight];
        highlight.path = [UIBezierPath bezierPathWithRoundedRect:frame cornerRadius:8.0f].CGPath;
        return;
    }

    if (recognizer.state == UIGestureRecognizerStateEnded)
    {
        id identifier = [self.dragEntry objectForKeyedSubscript:@"id"];
        CGFloat deltaY = point.y - self.dragPoint.y;
        if (fabs(deltaY) <= 8.0f)
        {
            OGPluginUIProfileEditEvent(controller, @{
                @"target": @"blocks",
                @"id": identifier,
                @"gesture": @"tap"
            });
        }
        else if (self.resizing)
        {
            CGFloat height = MIN(1600.0f, MAX(32.0f, self.dragFrame.size.height + deltaY));
            OGPluginUIProfileEditEvent(controller, @{
                @"target": @"blocks",
                @"id": identifier,
                @"gesture": @"resize",
                @"height": @(height)
            });
        }
        else
        {
            CGFloat targetY = CGRectGetMidY(self.dragFrame) + deltaY;
            NSUInteger index = 0;
            NSArray *hitBlocks = [state hitBlocks];
            for (NSDictionary *entry in hitBlocks)
            {
                NSArray *frameValue = [entry objectForKeyedSubscript:@"frame"];
                if (![frameValue isKindOfClass:[NSArray class]] || frameValue.count != 4)
                    continue;
                float y = (float)[OGProfileBlockNumber(frameValue, 1, @0) doubleValue];
                float height = (float)[OGProfileBlockNumber(frameValue, 3, @0) doubleValue];
                if (targetY >= y + height * 0.5f)
                    index++;
            }
            NSUInteger count = hitBlocks.count;
            if (count > 0)
                count--;
            if (index > count)
                index = count;
            OGPluginUIProfileEditEvent(controller, @{
                @"target": @"blocks",
                @"id": identifier,
                @"gesture": @"move",
                @"to_index": @(index)
            });
        }
    }

    if (recognizer.state == UIGestureRecognizerStateEnded || recognizer.state == UIGestureRecognizerStateCancelled || recognizer.state == UIGestureRecognizerStateFailed)
    {
        self.dragEntry = nil;
        OGProfileRefreshEditHighlight(state);
    }
}

- (void)headerTap:(UITapGestureRecognizer *)recognizer
{
    UIViewController *controller = self.controller;
    id<OGProfileStateAccess> state = OGProfileStateForController(controller);
    if (recognizer.state == UIGestureRecognizerStateEnded && [state editing])
    {
        UIView *surface = [state headerEditSurface];
        CGPoint point = [recognizer locationInView:surface];
        NSArray *names = @[@"name", @"avatar", @"status", @"bio", @"actions", @"banner"];
        for (NSString *name in names)
        {
            UIView *view = [[state headerParts] objectForKeyedSubscript:name];
            if (view == nil && [name isEqualToString:@"banner"])
                view = [state banner];
            if (view == nil)
                continue;
            CGRect rect = [view convertRect:view.bounds toView:surface];
            if (CGRectContainsPoint(rect, point))
            {
                OGPluginUIProfileEditEvent(controller, @{
                    @"target": name,
                    @"gesture": @"tap"
                });
                break;
            }
        }
    }
}

- (void)pressAction:(NSString *)action
{
    if (action.length == 0)
        return;
    UIViewController *controller = self.controller;
    id<OGProfileStateAccess> state = OGProfileStateForController(controller);
    if ([state editing])
    {
        OGPluginUIProfileEditEvent(controller, @{
            @"target": @"actions",
            @"gesture": @"tap"
        });
    }
    else
    {
        OGPluginUIProfileAction(controller, action, @"tap", true);
    }
}

- (void)paletteTapped
{
    UIViewController *controller = self.controller;
    id<OGProfileStateAccess> state = OGProfileStateForController(controller);
    NSString *gesture = [state editing] ? @"palette" : @"start";
    OGPluginUIProfileEditEvent(controller, @{
        @"target": @"palette",
        @"gesture": gesture
    });
}

- (void)presetsTapped
{
    OGPluginUIProfileEditEvent(self.controller, @{
        @"target": @"palette",
        @"gesture": @"presets"
    });
}

- (void)profileControl:(UIView *)sender
{
    NSArray *names = @[@"cancel", @"save", @"workshop", @"publish", @"ai", @"presets", @"palette"];
    NSInteger tag = sender.tag;
    if (tag < 0 || tag >= (NSInteger)names.count)
        return;
    NSString *name = [names objectAtIndexedSubscript:(NSUInteger)tag];
    OGPluginUIProfileEditEvent(self.controller, @{
        @"target": @"toolbar",
        @"gesture": name
    });
}

@end

#endif
