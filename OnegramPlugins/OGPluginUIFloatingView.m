#import "OGPluginUIFloatingView.h"

#if OG_PLUGINS_AVAILABLE

#import "OGPluginSDKDecoration.h"
#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

@implementation OGPluginUIFloatingView

- (instancetype)initWithDescription:(id)description identifier:(NSString *)identifier size:(float)size offsetX:(float)offsetX offsetY:(float)offsetY
{
    self = [super initWithFrame:CGRectZero];
    if (self == nil)
        return nil;
    self->_identifier = [identifier copy];
    self->_side = MIN(128.0f, size);
    if (self->_side <= 48.0f)
        self->_side = 48.0f;
    self->_offsetX = offsetX;
    self->_offsetY = offsetY;
    self->_item = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, self->_side, self->_side)];
    [self->_item setBackgroundColor:[UIColor clearColor]];
    UIView *scene = [OGPluginSDKDecoration sceneViewWithDescription:description];
    if (scene != nil)
    {
        [scene setFrame:[self->_item bounds]];
        [scene setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
        [self->_item addSubview:scene];
    }
    [self addSubview:self->_item];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped:)];
    [self->_item addGestureRecognizer:tap];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panned:)];
    [self->_item addGestureRecognizer:pan];
    [self->_item setAccessibilityLabel:@"Streak pet"];
    [self->_item setIsAccessibilityElement:YES];
    return self;
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event
{
    return CGRectContainsPoint([[self item] frame], point);
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGRect bounds = self.bounds;
    float offsetX = self->_offsetX > 0.0f ? self->_offsetX : 0.0f;
    float maximumX = MAX((float)bounds.size.width - self->_side, 0.0f);
    offsetX = MIN(offsetX, maximumX);
    self->_offsetX = offsetX;
    float offsetY = self->_offsetY > 0.0f ? self->_offsetY : 0.0f;
    float maximumY = MAX((float)bounds.size.height - self->_side, 0.0f);
    offsetY = MIN(offsetY, maximumY);
    self->_offsetY = offsetY;
    [[self item] setFrame:CGRectMake((float)bounds.size.width - self->_side - self->_offsetX, self->_offsetY, self->_side, self->_side)];
}

- (void)tapped:(UITapGestureRecognizer *)gesture
{
    if ([gesture state] != UIGestureRecognizerStateEnded)
        return;
    OGPluginUIEmitEvent(@"sdk_floating_tap", @{@"id": self->_identifier}, nil, nil);
}

- (void)panned:(UIPanGestureRecognizer *)gesture
{
    CGPoint translation = [gesture translationInView:self];
    self->_offsetX -= translation.x;
    self->_offsetY += translation.y;
    [gesture setTranslation:CGPointZero inView:self];
    [self setNeedsLayout];
    [self layoutIfNeeded];
    if ([gesture state] == UIGestureRecognizerStateEnded)
    {
        OGPluginUIEmitEvent(@"sdk_floating_position", @{
            @"id": self->_identifier,
            @"x": @(self->_offsetX),
            @"y": @(self->_offsetY)
        }, nil, nil);
    }
}

- (void)removeFromSuperview
{
    NSArray *subviews = [[[self item] subviews] copy];
    for (id subview in subviews)
    {
        if ([subview respondsToSelector:@selector(stop)])
            [subview performSelector:@selector(stop)];
    }
    [super removeFromSuperview];
}

@end

#endif
