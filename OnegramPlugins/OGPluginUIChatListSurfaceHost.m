#import "OGPluginUIChatListSurfaceHost.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

static char OGSurfaceAssociatedIdentifier;
static char OGSurfaceAssociatedAction;
static char OGSurfaceAssociatedBadge;

static UIButton *OGSurfaceCreateButton(OGPluginUIChatListSurfaceHost *host, NSString *identifier, NSString *action, NSString *title)
{
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    [button setTitle:title forState:UIControlStateNormal];
    [[button titleLabel] setFont:[UIFont boldSystemFontOfSize:13.0]];
    [[button titleLabel] setLineBreakMode:UILineBreakModeTailTruncation];
    [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [button setTitleColor:[UIColor lightGrayColor] forState:UIControlStateHighlighted];
    [button setBackgroundColor:[UIColor colorWithRed:0.18 green:0.53 blue:0.83 alpha:1.0]];
    [[button layer] setCornerRadius:10.0];
    [button addTarget:host action:@selector(activate:) forControlEvents:UIControlEventTouchUpInside];
    objc_setAssociatedObject(button, &OGSurfaceAssociatedIdentifier, identifier, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(button, &OGSurfaceAssociatedAction, action, OBJC_ASSOCIATION_COPY_NONATOMIC);
    return button;
}

@implementation OGPluginUIChatListSurfaceHost

- (void)refreshLoad
{
    UIViewController *controller = [self controller];
    UITableView *tableView = [self tableView];
    id config = OGPluginUISurfaceConfig(@"load");
    if (config == nil || tableView == nil || controller == nil)
    {
        [[self loadPanel] setActive:NO tableView:nil];
        [[self loadPanel] removeFromSuperview];
        [self setLoadPanel:nil];
        [self setLoadIdentifier:nil];
        return;
    }
    id identifier = [config objectForKeyedSubscript:@"id"];
    OGPluginChatListLoadPanel *panel = [self loadPanel];
    if (panel == nil || ![[self loadIdentifier] isEqualToString:identifier])
    {
        [panel setActive:NO tableView:nil];
        [panel removeFromSuperview];
        NSString *copied = [identifier copy];
        __block NSString *blockIdentifier = copied;
        void (^action)(id) = ^(id event)
        {
            if ([blockIdentifier length] == 0)
                return;
            if (!OGPluginUIWants((OGPluginUIInterest)0x2000))
                return;
            OGPluginUIEmitEvent(@"sdk_chat_list_action", @{@"id": blockIdentifier, @"action": event}, nil, nil);
        };
        panel = [[OGPluginChatListLoadPanel alloc] initWithTitle:[config objectForKeyedSubscript:@"title"] labels:[config objectForKeyedSubscript:@"labels"] action:action];
        CGRect bounds = controller.view.bounds;
        CGFloat width = MIN(340.0, bounds.size.width - 24.0);
        if (width <= 180.0)
            width = 180.0;
        [panel setFrame:CGRectMake(12.0, 12.0, width, 244.0)];
        [self setLoadPanel:panel];
        [self setLoadIdentifier:copied];
    }
    panel = [self loadPanel];
    [panel updateTitle:[config objectForKeyedSubscript:@"title"] labels:[config objectForKeyedSubscript:@"labels"]];
    [panel setHidden:[self visible] ? NO : YES];
    if ([panel superview] != controller.view)
        [controller.view addSubview:panel];
    [panel setActive:[self visible] tableView:tableView];
}

- (void)activate:(id)sender
{
    NSString *identifier = objc_getAssociatedObject(sender, &OGSurfaceAssociatedIdentifier);
    NSString *action = objc_getAssociatedObject(sender, &OGSurfaceAssociatedAction);
    if ([identifier length] != 0 && [action length] != 0)
    {
        if (OGPluginUIWants((OGPluginUIInterest)0x2000))
            OGPluginUIEmitEvent(@"sdk_chat_list_action", @{@"id": identifier, @"action": action}, nil, nil);
    }
}

- (void)positionBell
{
    UIViewController *controller = [self controller];
    UIView *view = controller.view;
    UIButton *button = [self bellButton];
    if (view == nil || button == nil)
        return;
    CGRect bounds = view.bounds;
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;
    NSString *dock = [self bellDock];
    BOOL left = [dock isEqualToString:@"folders_left"] || [dock isEqualToString:@"fab_left"];
    CGFloat x = left ? 8.0 : MAX(width - 56.0, 8.0);
    CGFloat minimumHeight = MAX(height - 56.0, 8.0);
    CGFloat y;
    if ([dock hasPrefix:@"fab_"])
        y = height - ([dock isEqualToString:@"fab_left"] ? 64.0 : 126.0);
    else
        y = MIN(MAX(CGRectGetMinY([[self tableView] frame]) + 8.0, 8.0), minimumHeight);
    if (y > minimumHeight)
        y = minimumHeight;
    if (y <= 8.0)
        y = 8.0;
    [button setFrame:CGRectMake(x, y, 48.0, 48.0)];
}

- (void)moveBell:(UILongPressGestureRecognizer *)gesture
{
    UIButton *button = [self bellButton];
    UIViewController *controller = [self controller];
    UIView *view = controller.view;
    if (button == nil || view == nil)
        return;
    UIGestureRecognizerState state = [gesture state];
    CGRect bounds = view.bounds;
    if (state == UIGestureRecognizerStateBegan || state == UIGestureRecognizerStateChanged)
    {
        CGPoint location = [gesture locationInView:view];
        CGFloat x = MIN(MAX(location.x, 24.0), bounds.size.width - 24.0);
        CGFloat y = MIN(MAX(location.y, 24.0), bounds.size.height - 24.0);
        [button setCenter:CGPointMake(x, y)];
        [button setTransform:CGAffineTransformMakeScale(1.08f, 1.08f)];
    }
    else if (state == UIGestureRecognizerStateEnded || state == UIGestureRecognizerStateCancelled)
    {
        if (state == UIGestureRecognizerStateCancelled)
        {
            [button setTransform:CGAffineTransformIdentity];
            [self positionBell];
            return;
        }
        CGFloat height = bounds.size.height;
        CGFloat width = bounds.size.width;
        CGRect tableRect = [[self tableView] frame];
        CGFloat foldersY = MIN(MAX(CGRectGetMinY(tableRect) + 8.0, 8.0), MAX(height - 56.0, 8.0));
        CGFloat rightX = MAX(width - 56.0, 8.0);
        CGPoint candidates[4];
        candidates[0] = CGPointMake(rightX + 24.0, foldersY + 24.0);
        candidates[1] = CGPointMake(32.0, foldersY + 24.0);
        candidates[2] = CGPointMake(rightX + 24.0, MAX(height - 126.0, 8.0) + 24.0);
        candidates[3] = CGPointMake(32.0, MAX(height - 64.0, 8.0) + 24.0);
        NSArray *names = @[ @"folders_right", @"folders_left", @"fab_above", @"fab_left" ];
        CGPoint center = [button center];
        NSUInteger best = 0;
        CGFloat bestDistance = 3.4028235e38f;
        for (NSUInteger index = 0; index < 4; index++)
        {
            CGFloat dx = center.x - candidates[index].x;
            CGFloat dy = center.y - candidates[index].y;
            CGFloat distance = dx * dx + dy * dy;
            if (distance < bestDistance)
            {
                bestDistance = distance;
                best = index;
            }
        }
        [self setBellDock:[names objectAtIndexedSubscript:best]];
        [UIView animateWithDuration:0.18 animations:^
        {
            [button setTransform:CGAffineTransformIdentity];
            [self positionBell];
        }];
        if ([[self bellIdentifier] length] != 0 && OGPluginUIWants((OGPluginUIInterest)0x2000))
        {
            OGPluginUIEmitEvent(@"sdk_chat_list_action", @{
                @"id": [self bellIdentifier],
                @"action": @"move",
                @"dock": [self bellDock]
            }, nil, nil);
        }
    }
}

- (void)reorderPill:(UIPanGestureRecognizer *)gesture
{
    UIView *view = [gesture view];
    UIView *superview = [view superview];
    if (view == nil || superview == nil)
        return;
    UIGestureRecognizerState state = [gesture state];
    if (state == UIGestureRecognizerStateBegan)
    {
        [self setPillDragFrame:[view frame]];
        [superview bringSubviewToFront:view];
        CGAffineTransform transform = CGAffineTransformMakeScale(1.06f, 1.06f);
        [view setTransform:transform];
    }
    else if (state == UIGestureRecognizerStateChanged)
    {
        CGRect dragFrame = [self pillDragFrame];
        CGFloat half = dragFrame.size.width * 0.5f;
        CGFloat locationX = [gesture locationInView:superview].x;
        CGFloat width = [superview isKindOfClass:[UIScrollView class]] ? [(UIScrollView *)superview contentSize].width : [superview bounds].size.width;
        CGFloat maximum = width - half;
        CGFloat upper = half;
        if (half < maximum)
            upper = maximum;
        if (locationX > upper)
            locationX = upper;
        if (locationX < half)
            locationX = half;
        [view setCenter:CGPointMake(locationX, CGRectGetMidY(dragFrame))];
    }
    else if (state == UIGestureRecognizerStateEnded || state == UIGestureRecognizerStateCancelled)
    {
        CGRect dragFrame = [self pillDragFrame];
        [UIView animateWithDuration:0.18 animations:^
        {
            [view setTransform:CGAffineTransformIdentity];
            [view setFrame:dragFrame];
        }];
        if (state != UIGestureRecognizerStateCancelled)
        {
            NSString *identifier = objc_getAssociatedObject(view, &OGSurfaceAssociatedIdentifier);
            NSString *action = objc_getAssociatedObject(view, &OGSurfaceAssociatedAction);
            if ([identifier length] != 0 && [action hasPrefix:@"pill:"] && [action length] >= 6)
            {
                if (OGPluginUIWants((OGPluginUIInterest)0x2000))
                {
                    NSUInteger order = 0;
                    for (UIView *subview in [superview subviews])
                    {
                        if (subview == view || ![subview isKindOfClass:[UIButton class]])
                            continue;
                        if (CGRectGetMidX([subview frame]) < [view center].x)
                            order++;
                    }
                    NSString *formatted = [NSString stringWithFormat:@"order:%@:%lu", [action substringFromIndex:5], (unsigned long)order];
                    OGPluginUIEmitEvent(@"sdk_chat_list_action", @{@"id": identifier, @"action": formatted}, nil, nil);
                }
            }
        }
    }
}

- (UIButton *)createButtonWithIdentifier:(NSString *)identifier action:(NSString *)action title:(NSString *)title
{
    return OGSurfaceCreateButton(self, identifier, action, title);
}

- (void)refresh
{
    UIViewController *controller = [self controller];
    if (controller == nil)
        return;
    id config = OGPluginUISurfaceConfig(@"bell");
    if (config == nil || [self tableView] == nil)
    {
        [[self bellButton] removeFromSuperview];
        [self setBellButton:nil];
        [self setBellIdentifier:nil];
        [self refreshLoad];
        return;
    }
    id identifier = [config objectForKeyedSubscript:@"id"];
    UIButton *button = [self bellButton];
    if (button == nil || ![[self bellIdentifier] isEqualToString:identifier])
    {
        [button removeFromSuperview];
        button = OGSurfaceCreateButton(self, identifier, @"tap", @"🔔");
        [self setBellButton:button];
        [button setAutoresizingMask:9];
        UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(moveBell:)];
        [hold setMinimumPressDuration:0.4];
        [button addGestureRecognizer:hold];
        [self setBellIdentifier:identifier];
    }
    [self setBellDock:[config objectForKeyedSubscript:@"dock"]];
    [button setAccessibilityLabel:[config objectForKeyedSubscript:@"title"]];
    NSUInteger badge = [[config objectForKeyedSubscript:@"badge"] unsignedIntegerValue];
    [button setTitle:@"🔔" forState:UIControlStateNormal];
    UIView *dot = objc_getAssociatedObject(button, &OGSurfaceAssociatedBadge);
    if (dot == nil)
    {
        dot = [[UIView alloc] initWithFrame:CGRectMake(34.0, 9.0, 9.0, 9.0)];
        [dot setBackgroundColor:[UIColor colorWithRed:0.98 green:0.29 blue:0.28 alpha:1.0]];
        [[dot layer] setCornerRadius:4.5];
        [dot setUserInteractionEnabled:NO];
        [button addSubview:dot];
        objc_setAssociatedObject(button, &OGSurfaceAssociatedBadge, dot, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [dot setHidden:badge == 0];
    [self positionBell];
    [button setHidden:[self visible] ? NO : YES];
    if ([button superview] != controller.view)
        [controller.view addSubview:button];
    [self refreshLoad];
}

- (NSArray *)rightBarItems:(NSArray *)items
{
    id config = OGPluginUISurfaceConfig(@"header");
    NSMutableArray *result = [items mutableCopy];
    if (result == nil)
        result = [[NSMutableArray alloc] init];
    if (config != nil)
    {
        id identifier = [config objectForKeyedSubscript:@"id"];
        id title = [config objectForKeyedSubscript:@"title"];
        if ([title length] == 0)
            title = @"🔔";
        UIBarButtonItem *headerItem = [self headerItem];
        if (headerItem != nil && [objc_getAssociatedObject(headerItem, &OGSurfaceAssociatedIdentifier) isEqualToString:identifier])
        {
            [headerItem setTitle:title];
        }
        else
        {
            headerItem = [[UIBarButtonItem alloc] initWithTitle:title style:UIBarButtonItemStylePlain target:self action:@selector(activate:)];
            [self setHeaderItem:headerItem];
            objc_setAssociatedObject(headerItem, &OGSurfaceAssociatedIdentifier, identifier, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(headerItem, &OGSurfaceAssociatedAction, @"tap", OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [result addObject:headerItem];
    }
    else
    {
        [self setHeaderItem:nil];
    }
    return result;
}

@end

#endif
