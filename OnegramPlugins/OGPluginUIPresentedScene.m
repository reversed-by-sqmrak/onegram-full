#import "OGPluginUIPresentedScene.h"

#if OG_PLUGINS_AVAILABLE

#import "OGPluginSDKDecoration.h"
#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"

@implementation OGPluginUIPresentedScene

- (instancetype)initWithDescription:(id)description identifier:(NSString *)identifier hint:(NSString *)hint
{
    self = [super initWithFrame:CGRectZero];
    if (self == nil)
        return nil;
    self->_identifier = [identifier copy];
    [self setBackgroundColor:[UIColor colorWithWhite:0.0 alpha:0.95]];
    self->_scene = [OGPluginSDKDecoration sceneViewWithDescription:description];
    if (self->_scene != nil)
    {
        [self->_scene setFrame:[self bounds]];
        [self->_scene setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
        [self addSubview:self->_scene];
    }
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(12.0, 0.0, 0.0, 30.0)];
    [label setText:hint];
    [label setTextColor:[UIColor colorWithWhite:1.0 alpha:0.75]];
    [label setBackgroundColor:[UIColor clearColor]];
    [label setFont:[UIFont systemFontOfSize:13.0]];
    [label setTextAlignment:UITextAlignmentCenter];
    [label setTag:41];
    [label setHidden:YES];
    [label setAutoresizingMask:10];
    [self addSubview:label];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped:)];
    [self addGestureRecognizer:tap];
    __weak OGPluginUIPresentedScene *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5000000000LL), dispatch_get_main_queue(), ^
    {
        OGPluginUIPresentedScene *strongSelf = weakSelf;
        if ([strongSelf superview] != nil)
        {
            [strongSelf setDismissible:1];
            [[strongSelf viewWithTag:41] setHidden:NO];
        }
    });
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    UILabel *label = (UILabel *)[self viewWithTag:41];
    CGRect bounds = self.bounds;
    [label setFrame:CGRectMake(12.0, bounds.size.height - 64.0, bounds.size.width - 24.0, 30.0)];
}

- (void)tapped:(UITapGestureRecognizer *)gesture
{
    if (self->_dismissible != 0 && [gesture state] == UIGestureRecognizerStateEnded)
        [self close];
}

- (void)close
{
    if ([self superview] == nil)
        return;
    [self removeFromSuperview];
    OGPluginUIEmitEvent(@"sdk_scene_dismiss", @{@"id": self->_identifier}, nil, nil);
}

- (void)removeFromSuperview
{
    if ([self->_scene respondsToSelector:@selector(stop)])
        [self->_scene performSelector:@selector(stop)];
    [super removeFromSuperview];
}

@end

#endif
