#import "OGPluginSDKInput.h"

#if OG_PLUGINS_AVAILABLE

#import <objc/runtime.h>

#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"
#import "OGSDKInputHolder.h"

static IMP OGSDKInputLayoutOriginal = NULL;
static bool OGSDKInputLayoutSwizzledOnce = false;

static void OGSDKInputLayoutSwizzled(id self, SEL command)
{
    if (OGSDKInputLayoutOriginal != NULL)
        ((void (*)(id, SEL))OGSDKInputLayoutOriginal)(self, command);
    OGSDKInputHolder *holder = objc_getAssociatedObject(self, &OGPluginUIInputLayoutKey);
    UIViewController *controller = [holder controller];
    if (controller != nil)
        OGPluginUILayoutInput(controller);
}

@implementation OGPluginSDKInput

+ (void)updateButtons:(NSArray *)buttons controller:(UIViewController *)controller
{
    if (![NSThread isMainThread])
        return;
    if (![buttons isKindOfClass:[NSArray class]] || controller == nil)
        return;
    Ivar ivar = class_getInstanceVariable([controller class], "_inputTextPanel");
    if (ivar == NULL)
        return;
    UIView *panel = object_getIvar(controller, ivar);
    if (![panel isKindOfClass:[UIView class]])
        return;
    if (!OGSDKInputLayoutSwizzledOnce)
    {
        OGPluginUISwizzle([panel class], @selector(layoutSubviews), (IMP)OGSDKInputLayoutSwizzled, &OGSDKInputLayoutOriginal);
        OGSDKInputLayoutSwizzledOnce = true;
    }
    OGSDKInputHolder *holder = objc_getAssociatedObject(controller, &OGPluginUIInputLayoutKey);
    if (holder == nil || [holder panel] != panel)
    {
        holder = objc_getAssociatedObject(panel, &OGPluginUIInputLayoutKey);
        if (holder == nil || [holder panel] != panel)
        {
            holder = [[OGSDKInputHolder alloc] init];
            [holder setButtons:[NSMutableArray array]];
            [holder setPanel:panel];
        }
        objc_setAssociatedObject(controller, &OGPluginUIInputLayoutKey, holder, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(panel, &OGPluginUIInputLayoutKey, holder, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [holder setController:controller];
    NSArray *oldButtons = [[holder buttons] copy];
    for (UIView *button in oldButtons)
        [button removeFromSuperview];
    [[holder buttons] removeAllObjects];
    for (id item in buttons)
    {
        if ([[holder buttons] count] > 2)
            break;
        if (![item isKindOfClass:[NSDictionary class]])
            break;
        id identifier = [item objectForKeyedSubscript:@"id"];
        id icon = [item objectForKeyedSubscript:@"icon"];
        if (![identifier isKindOfClass:[NSString class]] || [identifier length] == 0)
            continue;
        if (![icon isKindOfClass:[NSString class]])
            continue;
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        [button setTitle:icon forState:UIControlStateNormal];
        [button setTitleColor:[UIColor darkGrayColor] forState:UIControlStateNormal];
        [[button titleLabel] setFont:[UIFont systemFontOfSize:18.0]];
        [button setAccessibilityLabel:icon];
        [button addTarget:holder action:@selector(clicked:) forControlEvents:UIControlEventTouchUpInside];
        SEL key = @selector(clicked:);
        objc_setAssociatedObject(button, (void *)key, identifier, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [panel addSubview:button];
        [[holder buttons] addObject:button];
    }
    [panel setNeedsLayout];
    OGPluginUILayoutInput(controller);
}

@end

#endif
