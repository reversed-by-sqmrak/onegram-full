#import "OGPluginChatListLoadPanel.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>

#import "OGPluginChatListLoadTicker.h"

@implementation OGPluginChatListLoadPanel

- (instancetype)initWithTitle:(NSString *)title labels:(NSDictionary *)labels action:(void (^)(id))action
{
    self = [super initWithFrame:CGRectMake(12.0, 12.0, 300.0, 244.0)];
    if (self == nil)
        return nil;
    [self setAction:action];
    [self setLabels:labels];
    [self setBackgroundColor:[UIColor colorWithWhite:0.12 alpha:0.96]];
    [self.layer setCornerRadius:10.0];
    [self.layer setShadowColor:[[UIColor blackColor] CGColor]];
    [self.layer setShadowOpacity:0.28];
    [self.layer setShadowRadius:8.0];
    [self.layer setShadowOffset:CGSizeMake(0.0, 3.0)];
    [self setAutoresizingMask:36];
    self->_headingButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self->_headingButton addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventTouchUpInside];
    UIPanGestureRecognizer *drag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(drag:)];
    [self->_headingButton addGestureRecognizer:drag];
    [self addSubview:self->_headingButton];
    self->_headingText = [[UILabel alloc] init];
    [self->_headingText setBackgroundColor:[UIColor clearColor]];
    [self->_headingText setTextColor:[UIColor whiteColor]];
    [self->_headingText setFont:[UIFont boldSystemFontOfSize:13.0]];
    [self addSubview:self->_headingText];
    self->_body = [[UITextView alloc] init];
    [self->_body setBackgroundColor:[UIColor clearColor]];
    [self->_body setTextColor:[UIColor whiteColor]];
    [self->_body setFont:[UIFont fontWithName:@"Courier" size:11.0]];
    [self->_body setEditable:NO];
    [self addSubview:self->_body];
    NSMutableArray *buttons = [[NSMutableArray alloc] init];
    SEL actions[3] = { @selector(reset:), @selector(copyReport:), @selector(close:) };
    for (int index = 0; index < 3; index++)
    {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        [[button titleLabel] setFont:[UIFont boldSystemFontOfSize:12.0]];
        [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [button setBackgroundColor:[UIColor colorWithRed:0.18 green:0.53 blue:0.83 alpha:1.0]];
        [[button layer] setCornerRadius:10.0];
        [button addTarget:self action:actions[index] forControlEvents:UIControlEventTouchUpInside];
        [buttons addObject:button];
        [self addSubview:button];
    }
    [self setButtons:buttons];
    [self updateTitle:title labels:labels];
    [self reset:nil];
    return self;
}

- (void)dealloc
{
    [self->_link invalidate];
}

- (id)label:(NSString *)key fallback:(NSString *)fallback
{
    id value = [[self labels] objectForKeyedSubscript:key];
    if ([value isKindOfClass:[NSString class]] && [(NSString *)value length] != 0)
        return value;
    return fallback;
}

- (void)updateTitle:(NSString *)title labels:(NSDictionary *)labels
{
    [self setLabels:labels];
    [[self headingText] setText:[NSString stringWithFormat:@"%@ ▾", title]];
    NSArray *keys = @[ @"reset", @"copy", @"close" ];
    NSArray *fallbacks = @[ @"Reset", @"Copy", @"Close" ];
    NSArray *buttons = [self buttons];
    for (NSUInteger index = 0; index < [buttons count]; index++)
    {
        UIButton *button = [buttons objectAtIndexedSubscript:index];
        NSString *text = [self label:[keys objectAtIndexedSubscript:index] fallback:[fallbacks objectAtIndexedSubscript:index]];
        [button setTitle:text forState:UIControlStateNormal];
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGRect bounds = self.bounds;
    [[self headingButton] setFrame:CGRectMake(0.0, 0.0, bounds.size.width, 42.0)];
    [[self headingText] setFrame:CGRectMake(10.0, 6.0, bounds.size.width - 20.0, 30.0)];
    [[self body] setFrame:CGRectMake(7.0, 44.0, bounds.size.width - 14.0, 150.0)];
    NSArray *buttons = [self buttons];
    for (NSUInteger index = 0; index < [buttons count]; index++)
    {
        UIButton *button = [buttons objectAtIndexedSubscript:index];
        CGFloat x = (bounds.size.width - 16.0) * (CGFloat)index / 3.0 + 8.0;
        [button setFrame:CGRectMake(x, 200.0, (bounds.size.width - 28.0) / 3.0, 36.0)];
    }
}

- (void)notify:(id)event
{
    void (^action)(id) = [self action];
    if (action != nil)
        action(event);
}

- (void)reset:(id)sender
{
    self->_lastFrame = 0.0;
    self->_started = 0.0;
    self->_lastReport = 0.0;
    self->_total = 0.0;
    self->_peak = 0.0;
    self->_runPeak = 0.0;
    self->_frames = 0;
    self->_slow = 0;
    [self setReport:@""];
    [[self body] setText:@""];
    if (sender != nil)
        [self notify:@"reset"];
}

- (void)copyReport:(id)sender
{
    if ([[self report] length] != 0)
        [[UIPasteboard generalPasteboard] setString:[self report]];
    [self notify:@"copy"];
}

- (void)close:(id)sender
{
    [self notify:@"close"];
}

- (void)toggle:(id)sender
{
    [self setCollapsed:![self collapsed]];
    CGRect frame = [self frame];
    frame.size.height = [self collapsed] ? 44.0 : 244.0;
    [self setFrame:frame];
    [[self body] setHidden:[self collapsed] ? YES : NO];
    for (UIButton *button in [self buttons])
        [button setHidden:[self collapsed] ? YES : NO];
    [self notify:@"collapse"];
}

- (void)drag:(UIPanGestureRecognizer *)gesture
{
    UIView *superview = [self superview];
    if (superview == nil)
        return;
    UIGestureRecognizerState state = [gesture state];
    if (state == UIGestureRecognizerStateBegan)
    {
        [self setDragOrigin:[gesture locationInView:superview]];
        [self setDragFrame:[self frame]];
    }
    else if (state == UIGestureRecognizerStateChanged)
    {
        CGPoint location = [gesture locationInView:superview];
        CGRect dragFrame = [self dragFrame];
        CGPoint origin = [self dragOrigin];
        CGRect bounds = superview.bounds;
        CGFloat x = dragFrame.origin.x + location.x - origin.x;
        x = MIN(MAX(x, 0.0), bounds.size.width - dragFrame.size.width);
        CGFloat y = dragFrame.origin.y + location.y - origin.y;
        y = MIN(MAX(y, 0.0), bounds.size.height - dragFrame.size.height);
        [self setFrame:CGRectMake(x, y, dragFrame.size.width, dragFrame.size.height)];
    }
}

- (BOOL)visibleInWindow
{
    UITableView *tableView = [self trackedList];
    UIWindow *window = [tableView window];
    if ([self isHidden] || window == nil)
        return NO;
    if ([self window] != window)
        return NO;
    if (tableView == nil)
        return NO;
    CGRect rect = [tableView convertRect:[tableView bounds] toView:window];
    for (UIView *view = tableView; view != nil; view = [view superview])
    {
        if (view == window)
            break;
        if ([view isHidden] || [view alpha] <= 0.01f)
            return NO;
        CGRect frame = [view convertRect:[view bounds] toView:window];
        rect = CGRectIntersection(rect, frame);
        if (CGRectIsNull(rect) || CGRectIsEmpty(rect))
            return NO;
    }
    rect = CGRectIntersection(rect, [window bounds]);
    return !CGRectIsNull(rect) && !CGRectIsEmpty(rect);
}

- (void)setActive:(char)active tableView:(UITableView *)tableView
{
    [self setTrackedList:tableView];
    if (active)
    {
        if ([self link] == nil)
        {
            OGPluginChatListLoadTicker *ticker = [[OGPluginChatListLoadTicker alloc] init];
            [ticker setPanel:self];
            [self setTicker:ticker];
            [self setLink:[CADisplayLink displayLinkWithTarget:ticker selector:@selector(tick:)]];
            [[self link] addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        }
    }
    BOOL paused = YES;
    if (active)
        paused = ![self visibleInWindow];
    [[self link] setPaused:paused];
}

- (void)sampleFrame:(CADisplayLink *)link
{
    double timestamp = [link timestamp];
    if (self->_started == 0.0)
    {
        self->_started = timestamp;
        self->_lastReport = timestamp;
    }
    if (self->_lastFrame > 0.0)
    {
        double delta = timestamp - self->_lastFrame;
        if (delta > 0.0 && delta < 1.0)
        {
            self->_total += delta;
            if (self->_peak < delta)
                self->_peak = delta;
            if (self->_runPeak < delta)
                self->_runPeak = delta;
            self->_frames++;
            double duration = [link duration];
            double threshold = duration <= 0.0 ? (1.0 / 48.0) : duration * 1.25;
            if (delta > threshold)
                self->_slow++;
        }
    }
    self->_lastFrame = timestamp;
    double elapsed = timestamp - self->_lastReport;
    if (elapsed < 1.0)
        return;
    if ([self visibleInWindow])
    {
        double average = 0.0;
        double frames = (double)self->_frames;
        if (self->_frames != 0)
            average = self->_total * 1000.0 / frames;
        NSString *fpsLabel = [self label:@"fps" fallback:@"Display intervals/s"];
        NSString *averageLabel = [self label:@"average" fallback:@"avg"];
        NSString *peakLabel = [self label:@"peak" fallback:@"peak"];
        NSString *slowLabel = [self label:@"slow" fallback:@"Over budget"];
        NSString *runLabel = [self label:@"run" fallback:@"Run"];
        NSString *runPeakLabel = [self label:@"peak" fallback:@"peak"];
        NSString *intervalsLabel = [self label:@"intervals" fallback:@"Display-link timing is not GPU or per-cell UI profiling."];
        double span = elapsed > 0.001 ? elapsed : 0.001;
        NSString *report = [NSString stringWithFormat:@"%@: %.1f\n%@ %.2f · %@ %.2f ms\n%@: %lu/%lu\n%@: %.1f s · %@ %.2f ms\n\n%@",
                            fpsLabel, frames / span,
                            averageLabel, average,
                            peakLabel, self->_peak * 1000.0,
                            slowLabel, (unsigned long)self->_slow, (unsigned long)self->_frames,
                            runLabel, timestamp - self->_started,
                            runPeakLabel, self->_runPeak * 1000.0,
                            intervalsLabel];
        [self setReport:report];
        if (![self collapsed])
            [[self body] setText:[self report]];
        self->_frames = 0;
        self->_slow = 0;
        self->_total = 0.0;
        self->_peak = 0.0;
        self->_lastReport = timestamp;
    }
    else
    {
        self->_frames = 0;
        self->_slow = 0;
        self->_total = 0.0;
        self->_peak = 0.0;
        self->_lastReport = timestamp;
        self->_lastFrame = 0.0;
    }
}

@end

#endif
