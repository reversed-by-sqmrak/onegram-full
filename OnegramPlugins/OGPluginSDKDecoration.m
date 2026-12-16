#import "OGPluginSDKDecoration.h"

#if OG_PLUGINS_AVAILABLE

#import <CoreText/CoreText.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>

#import "../Telegraph/TGModernConversationTitleView.h"
#import "../Telegraph/TGModernTextViewModel.h"
#import "../legacy/TelegraphKit/TGDialogListCell.h"
#import "OGPluginSceneView.h"
#import "OGPluginUI.h"
#import "OGPluginUIPrivate.h"
#import "OGSDKDecorationViews.h"

@interface OGPluginUIBridge (OGSDKDecorationValidation)
+ (BOOL)validateMessageCell:(id)cell controller:(id)controller generation:(id)generation messageId:(int)messageId;
+ (BOOL)validateDialogCell:(id)cell generation:(id)generation;
+ (BOOL)validateProfileController:(id)controller generation:(id)generation;
@end

@interface OGPluginProfile : NSObject
+ (void)resetController:(id)controller;
+ (void)applyStyle:(id)style toController:(id)controller;
+ (void)applyAvatarFrameView:(id)frameView nameEmojiView:(id)nameEmojiView nameColor:(id)nameColor gradient:(id)gradient toController:(id)controller;
+ (void)applyFields:(id)fields buttons:(id)buttons toController:(id)controller;
+ (void)applyRows:(id)rows order:(id)order hiddenSections:(id)hiddenSections toController:(id)controller;
@end

static char OGSDKMessageKey;
static char OGSDKDialogKey;
static char OGSDKProfileKey;
static char OGSDKDialogDescriptionKey;
static NSMutableDictionary *OGSDKPlayerThemes = nil;

static IMP OGSDKDialogResetViewOriginal;
static IMP OGSDKDialogPrepareForReuseOriginal;
static IMP OGSDKDialogDidMoveToWindowOriginal;
static IMP OGSDKDialogLayoutSubviewsOriginal;
static IMP OGSDKTitleDidMoveToWindowOriginal;
static IMP OGSDKTitleSetTitleOriginal;

static id OGSDKCall0(id object, NSString *selectorName)
{
    if (object == nil)
        return nil;
    SEL selector = NSSelectorFromString(selectorName);
    if (![object respondsToSelector:selector])
        return nil;
    return ((id (*)(id, SEL))objc_msgSend)(object, selector);
}

static void OGSDKCallInteger(id object, NSString *selectorName, NSInteger value)
{
    if (object == nil)
        return;
    SEL selector = NSSelectorFromString(selectorName);
    if (![object respondsToSelector:selector])
        return;
    ((void (*)(id, SEL, NSInteger))objc_msgSend)(object, selector, value);
}

static id OGSDKIvarValue(id object, const char *name)
{
    Class class = [object class];
    while (class != Nil)
    {
        Ivar ivar = class_getInstanceVariable(class, name);
        if (ivar != NULL)
        {
            id value = object_getIvar(object, ivar);
            return value;
        }
        class = class_getSuperclass(class);
    }
    return nil;
}

static UIColor *OGSDKColorFromValue(id value)
{
    if ([value isKindOfClass:[UIColor class]])
        return value;
    if ([value isKindOfClass:[NSNumber class]])
    {
        unsigned int argb = [value unsignedIntValue];
        return [UIColor colorWithRed:(CGFloat)((argb >> 16) & 0xFF) / 255.0f green:(CGFloat)((argb >> 8) & 0xFF) / 255.0f blue:(CGFloat)(argb & 0xFF) / 255.0f alpha:(CGFloat)((argb >> 24) & 0xFF) / 255.0f];
    }
    if ([value isKindOfClass:[NSString class]])
    {
        NSString *string = value;
        if ([string isEqualToString:@"clear"])
            return [UIColor clearColor];
        if ([string isEqualToString:@"white"])
            return [UIColor whiteColor];
        if ([string isEqualToString:@"black"])
            return [UIColor blackColor];
        if ([string hasPrefix:@"#"])
            string = [string substringFromIndex:1];
        if ([string length] == 6 || [string length] == 8)
        {
            unsigned int color = (unsigned int)strtoul([string UTF8String], NULL, 16);
            if ([string length] == 6)
                color |= 0xFF000000;
            return [UIColor colorWithRed:(CGFloat)((color >> 16) & 0xFF) / 255.0f green:(CGFloat)((color >> 8) & 0xFF) / 255.0f blue:(CGFloat)(color & 0xFF) / 255.0f alpha:(CGFloat)((color >> 24) & 0xFF) / 255.0f];
        }
        return nil;
    }
    if ([value isKindOfClass:[NSArray class]] && [value count] >= 3)
    {
        CGFloat red = [[value objectAtIndexedSubscript:0] doubleValue];
        CGFloat green = [[value objectAtIndexedSubscript:1] doubleValue];
        CGFloat blue = [[value objectAtIndexedSubscript:2] doubleValue];
        CGFloat alpha = [value count] >= 4 ? [[value objectAtIndexedSubscript:3] doubleValue] : 1.0f;
        if (red > 1.0f || green > 1.0f || blue > 1.0f || alpha > 1.0f)
        {
            red /= 255.0f;
            green /= 255.0f;
            blue /= 255.0f;
            alpha /= 255.0f;
        }
        return [UIColor colorWithRed:red green:green blue:blue alpha:alpha];
    }
    if ([value isKindOfClass:[NSDictionary class]])
    {
        id color = [value objectForKeyedSubscript:@"color"];
        if (color != nil)
            return OGSDKColorFromValue(color);
    }
    return nil;
}

static NSArray *OGSDKGradientFromValue(id value)
{
    if (value == nil)
        return nil;
    if ([value isKindOfClass:[NSArray class]])
    {
        NSMutableArray *colors = [NSMutableArray array];
        for (id item in value)
        {
            UIColor *color = OGSDKColorFromValue(item);
            if (color != nil)
                [colors addObject:color];
        }
        return [colors count] != 0 ? colors : nil;
    }
    if ([value isKindOfClass:[NSDictionary class]])
        return OGSDKGradientFromValue([value objectForKeyedSubscript:@"colors"]);
    UIColor *color = OGSDKColorFromValue(value);
    return color != nil ? @[ color ] : nil;
}

static UIFont *OGSDKFontFromDescription(id value)
{
    if (![value isKindOfClass:[NSDictionary class]])
        return nil;
    NSDictionary *description = value;
    double size = [[description objectForKeyedSubscript:@"size"] doubleValue];
    if (size < 9.0 || size > 32.0)
        size = size < 9.0 ? 9.0 : 32.0;
    id presetValue = [description objectForKeyedSubscript:@"preset"];
    if ([presetValue isKindOfClass:[NSNumber class]])
    {
        NSInteger preset = [presetValue integerValue];
        if (preset >= 1 && preset <= 5)
        {
            NSArray *names = @[ @"Helvetica", @"Georgia-Bold", @"Courier-Bold", @"Helvetica-BoldOblique", @"HelveticaNeue-CondensedBold" ];
            NSString *name = [names objectAtIndexedSubscript:(NSUInteger)(preset - 1)];
            UIFont *font = [UIFont fontWithName:name size:(CGFloat)size];
            if (font != nil)
                return font;
            return [UIFont systemFontOfSize:(CGFloat)size];
        }
        return nil;
    }
    id pathValue = [description objectForKeyedSubscript:@"path"];
    if (![pathValue isKindOfClass:[NSString class]])
        return nil;
    NSString *extension = [[pathValue pathExtension] lowercaseString];
    if (![extension isEqualToString:@"ttf"] && ![extension isEqualToString:@"otf"])
        return nil;
    NSData *data = [NSData dataWithContentsOfFile:pathValue];
    if (data == nil)
        return nil;
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
    if (provider == NULL)
        return nil;
    CGFontRef graphicsFont = CGFontCreateWithDataProvider(provider);
    CGDataProviderRelease(provider);
    if (graphicsFont == NULL)
        return nil;
    CTFontManagerRegisterGraphicsFont(graphicsFont, NULL);
    CFStringRef postScriptName = CGFontCopyPostScriptName(graphicsFont);
    UIFont *font = nil;
    if (postScriptName != NULL)
    {
        font = [UIFont fontWithName:(__bridge NSString *)postScriptName size:(CGFloat)size];
        CFRelease(postScriptName);
    }
    if (font == nil)
    {
        CFStringRef fullName = CGFontCopyFullName(graphicsFont);
        if (fullName != NULL)
        {
            font = [UIFont fontWithName:(__bridge NSString *)fullName size:(CGFloat)size];
            CFRelease(fullName);
        }
    }
    CGFontRelease(graphicsFont);
    return font;
}

static NSDictionary *OGSDKSceneDescriptionFromValue(id value, CGSize size)
{
    if (![value isKindOfClass:[NSDictionary class]])
        return nil;
    NSDictionary *dictionary = value;
    if ([dictionary objectForKeyedSubscript:@"layers"] != nil || [dictionary objectForKeyedSubscript:@"kind"] != nil || [dictionary objectForKeyedSubscript:@"children"] != nil)
        return dictionary;
    id scene = [dictionary objectForKeyedSubscript:@"scene"];
    if ([scene isKindOfClass:[NSDictionary class]])
        return scene;
    id image = [dictionary objectForKeyedSubscript:@"image"];
    if (![image isKindOfClass:[NSString class]])
        image = [dictionary objectForKeyedSubscript:@"path"];
    if ([image isKindOfClass:[NSString class]])
    {
        return @{
            @"size": @[ @(size.width), @(size.height) ],
            @"layers": @[ @{
                @"kind": @"image",
                @"frame": @[ @0, @0, @(size.width), @(size.height) ],
                @"path": image,
                @"fit": @"stretch"
            } ]
        };
    }
    return nil;
}

static UIView *OGSDKViewFromValue(id value, CGSize size)
{
    NSDictionary *description = OGSDKSceneDescriptionFromValue(value, size);
    if (description == nil)
        return nil;
    OGPluginSceneView *view = [OGPluginSceneView viewWithDescription:description];
    if (view != nil)
        [view setFrame:CGRectMake(0.0, 0.0, size.width, size.height)];
    return view;
}

static UIView *OGSDKNameEmojiViewFromValue(id value)
{
    if (value == nil)
        return nil;
    if ([value isKindOfClass:[NSString class]])
    {
        UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(0.0, 0.0, 22.0, 22.0)];
        [label setText:value];
        [label setFont:[UIFont systemFontOfSize:16.0]];
        [label setTextAlignment:UITextAlignmentCenter];
        [label setBackgroundColor:[UIColor clearColor]];
        return label;
    }
    return OGSDKViewFromValue(value, CGSizeMake(22.0, 22.0));
}

static UILabel *OGSDKLabelInContainer(UIView *container)
{
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
    [label setBackgroundColor:[UIColor clearColor]];
    [label setTextColor:[UIColor whiteColor]];
    [label setFont:[UIFont boldSystemFontOfSize:10.0]];
    [label setTextAlignment:UITextAlignmentRight];
    [label setTransform:CGAffineTransformMakeScale(-1.0f, -1.0f)];
    [container addSubview:label];
    return label;
}

static OGSDKDecorationViews *OGSDKHolderForView(id view, const void *key, UIView *contentView)
{
    OGSDKDecorationViews *holder = objc_getAssociatedObject(view, key);
    if (holder == nil && contentView != nil)
    {
        holder = [[OGSDKDecorationViews alloc] init];
        UIView *container = [[UIView alloc] initWithFrame:[contentView bounds]];
        [container setBackgroundColor:[UIColor clearColor]];
        [container setUserInteractionEnabled:NO];
        [container setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
        [holder setContainer:container];
        [holder setRestores:[NSMutableArray array]];
        [holder setLayerRestores:[NSMutableArray array]];
        [holder setOverlays:[NSMutableArray array]];
        [holder setAnimatedLayers:[NSMutableArray array]];
        [holder setGradientLayers:[NSMutableArray array]];
        [holder setBaseAlpha:[contentView alpha]];
        [holder setBaseHidden:[contentView isHidden]];
        [contentView addSubview:container];
        objc_setAssociatedObject(view, key, holder, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return holder;
}

static void OGSDKDecorationCleanup(id view, const void *key)
{
    OGSDKDecorationViews *holder = objc_getAssociatedObject(view, key);
    if (holder == nil)
        return;
    UIView *avatarTarget = [holder avatarTarget];
    if (avatarTarget != nil)
        [avatarTarget layer].mask = [holder previousAvatarMask];
    [[holder avatarRing] removeFromSuperlayer];
    for (NSDictionary *restore in [holder layerRestores])
    {
        CALayer *layer = [restore objectForKeyedSubscript:@"layer"];
        if (layer == nil)
            continue;
        id color = [restore objectForKeyedSubscript:@"color"];
        if (color == [NSNull null])
            color = nil;
        [layer setShadowColor:(__bridge CGColorRef)color];
        [layer setShadowOpacity:[[restore objectForKeyedSubscript:@"opacity"] floatValue]];
        [layer setShadowRadius:[[restore objectForKeyedSubscript:@"radius"] floatValue]];
        id offset = [restore objectForKeyedSubscript:@"offset"];
        if ([offset isKindOfClass:[NSValue class]])
            [layer setShadowOffset:[offset CGSizeValue]];
    }
    for (UIView *overlay in [holder overlays])
    {
        if ([overlay isKindOfClass:[OGPluginSceneView class]])
            [(OGPluginSceneView *)overlay stop];
        [overlay removeFromSuperview];
    }
    for (CALayer *layer in [holder gradientLayers])
        [layer removeFromSuperlayer];
    [[holder backdrop] removeFromSuperview];
    [[holder badgeImage] removeFromSuperview];
    [[holder container] removeFromSuperview];
    objc_setAssociatedObject(view, key, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static UIView *OGSDKContentViewForBinding(id view)
{
    id contentView = OGSDKCall0(view, @"contentViewForBinding");
    if ([contentView isKindOfClass:[UIView class]])
        return contentView;
    return nil;
}

static void OGSDKRebindView(id view)
{
    id description = objc_getAssociatedObject(view, &OGSDKDialogDescriptionKey);
    if (description != nil)
        [OGPluginSDKDecoration applyDialog:description toCell:view];
}

static void OGSDKUpdateDialogLayout(id view)
{
    OGSDKDecorationViews *holder = objc_getAssociatedObject(view, &OGSDKDialogKey);
    if (holder == nil)
        return;
    UIView *container = [holder container];
    UIView *superview = [container superview];
    if (superview != nil)
        [container setFrame:[superview bounds]];
    UIView *backdrop = [holder backdrop];
    if ([backdrop superview] != nil)
        [backdrop setFrame:[[backdrop superview] bounds]];
    UIView *avatarFrame = [holder avatarFrame];
    if (avatarFrame != nil && [view isKindOfClass:[TGDialogListCell class]])
        [avatarFrame setFrame:[(TGDialogListCell *)view pluginDecorationAvatarRect]];
    UIView *badgeImage = [holder badgeImage];
    if (badgeImage != nil && [badgeImage superview] != nil)
    {
        CGRect bounds = [badgeImage.superview bounds];
        [badgeImage setFrame:CGRectMake(MAX(bounds.size.width - 24.0f, 0.0f), 2.0f, 22.0f, 22.0f)];
    }
    UILabel *badge = [holder badge];
    if (badge != nil && [badge superview] != nil)
    {
        CGRect bounds = [badge.superview bounds];
        [badge setFrame:CGRectMake(MAX(bounds.size.width - 50.0f, 0.0f), 3.0f, 50.0f, 17.0f)];
    }
}

static void OGSDKDialogResetView(id self, SEL command, bool keepState)
{
    if (OGSDKDialogResetViewOriginal != NULL)
        ((void (*)(id, SEL, bool))OGSDKDialogResetViewOriginal)(self, command, keepState);
    OGSDKRebindView(self);
}

static void OGSDKDialogPrepareForReuse(id self, SEL command)
{
    OGPluginUIDialogCellUnbind(self);
    if (OGSDKDialogPrepareForReuseOriginal != NULL)
        ((void (*)(id, SEL))OGSDKDialogPrepareForReuseOriginal)(self, command);
}

static void OGSDKDialogDidMoveToWindow(id self, SEL command)
{
    if (OGSDKDialogDidMoveToWindowOriginal != NULL)
        ((void (*)(id, SEL))OGSDKDialogDidMoveToWindowOriginal)(self, command);
    if ([self window] != nil)
        OGSDKRebindView(self);
    else
        OGPluginUIDialogCellUnbind(self);
}

static void OGSDKDialogLayoutSubviews(id self, SEL command)
{
    if (OGSDKDialogLayoutSubviewsOriginal != NULL)
        ((void (*)(id, SEL))OGSDKDialogLayoutSubviewsOriginal)(self, command);
    OGSDKUpdateDialogLayout(self);
}

static void OGSDKTitleDidMoveToWindow(id self, SEL command)
{
    if (OGSDKTitleDidMoveToWindowOriginal != NULL)
        ((void (*)(id, SEL))OGSDKTitleDidMoveToWindowOriginal)(self, command);
    if ([self window] != nil)
        OGSDKRebindView(self);
    else
        OGPluginUIDialogCellUnbind(self);
}

static void OGSDKTitleSetTitle(id self, SEL command, id title)
{
    if (OGSDKTitleSetTitleOriginal != NULL)
        ((void (*)(id, SEL, id))OGSDKTitleSetTitleOriginal)(self, command, title);
    OGSDKRebindView(self);
}

static void OGSDKRebindSubviews(UIView *view)
{
    if ([view isKindOfClass:[TGDialogListCell class]] || [view isKindOfClass:[TGModernConversationTitleView class]])
        OGSDKRebindView(view);
    for (UIView *subview in [view subviews])
        OGSDKRebindSubviews(subview);
}

@implementation OGPluginSDKDecoration

+ (void)setPlayerTheme:(id)theme forTrack:(id)track
{
    if (![NSThread isMainThread] || ![track isKindOfClass:[NSString class]])
        return;
    if (OGSDKPlayerThemes == nil)
        OGSDKPlayerThemes = [[NSMutableDictionary alloc] init];
    if ([theme isKindOfClass:[NSDictionary class]] && [theme count] != 0)
        [OGSDKPlayerThemes setObject:[theme copy] forKeyedSubscript:track];
    else
        [OGSDKPlayerThemes removeObjectForKey:track];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"OGSDKPlayerThemeChanged" object:nil];
}

+ (id)playerThemeForTrack:(id)track
{
    if (![NSThread isMainThread] || OGSDKPlayerThemes == nil)
        return nil;
    id theme = [OGSDKPlayerThemes objectForKeyedSubscript:track];
    if (theme == nil)
        theme = [OGSDKPlayerThemes objectForKeyedSubscript:@"*"];
    return theme;
}

+ (UIView *)sceneViewWithDescription:(id)description
{
    if (![NSThread isMainThread])
        return nil;
    return [OGPluginSceneView viewWithDescription:description];
}

+ (void)resetMessage:(id)message controller:(UIViewController *)controller
{
    if (![NSThread isMainThread])
        return;
    OGSDKDecorationViews *holder = objc_getAssociatedObject(message, &OGSDKMessageKey);
    for (NSDictionary *restore in [holder restores])
    {
        id bubble = [restore objectForKeyedSubscript:@"bubble"];
        if (bubble != nil)
        {
            OGSDKCallInteger(bubble, @"setPluginBubbleStyle:", 0);
            continue;
        }
        id modelObject = [restore objectForKeyedSubscript:@"model"];
        if (modelObject == nil)
            continue;
        if ([modelObject isKindOfClass:[TGModernTextViewModel class]])
        {
            TGModernTextViewModel *model = modelObject;
            id font = [restore objectForKeyedSubscript:@"font"];
            model.font = font == [NSNull null] ? NULL : (__bridge CTFontRef)font;
            id textColor = [restore objectForKeyedSubscript:@"text"];
            model.textColor = textColor == [NSNull null] ? nil : textColor;
            id linkColor = [restore objectForKeyedSubscript:@"link"];
            model.linkColor = linkColor == [NSNull null] ? nil : linkColor;
            [model refreshPluginColors];
        }
        else
        {
            id font = [restore objectForKeyedSubscript:@"font"];
            id textColor = [restore objectForKeyedSubscript:@"text"];
            id linkColor = [restore objectForKeyedSubscript:@"link"];
            if ([modelObject respondsToSelector:@selector(setFont:)])
                ((void (*)(id, SEL, id))objc_msgSend)(modelObject, @selector(setFont:), font == [NSNull null] ? nil : font);
            if ([modelObject respondsToSelector:@selector(setTextColor:)])
                ((void (*)(id, SEL, id))objc_msgSend)(modelObject, @selector(setTextColor:), textColor == [NSNull null] ? nil : textColor);
            if ([modelObject respondsToSelector:@selector(setLinkColor:)])
                ((void (*)(id, SEL, id))objc_msgSend)(modelObject, @selector(setLinkColor:), linkColor == [NSNull null] ? nil : linkColor);
            if ([modelObject respondsToSelector:@selector(refreshPluginColors)])
                ((void (*)(id, SEL))objc_msgSend)(modelObject, @selector(refreshPluginColors));
        }
    }
    UIView *contentView = OGSDKContentViewForBinding(message);
    if (holder != nil && contentView != nil)
    {
        [contentView setAlpha:[holder baseAlpha]];
        [contentView setHidden:[holder baseHidden]];
    }
    OGSDKDecorationCleanup(message, &OGSDKMessageKey);
}

+ (void)baseMessageStateDidChange:(id)message controller:(UIViewController *)controller
{
    OGSDKDecorationViews *holder = objc_getAssociatedObject(message, &OGSDKMessageKey);
    UIView *contentView = OGSDKContentViewForBinding(message);
    if (holder != nil && contentView != nil)
    {
        [holder setBaseAlpha:[contentView alpha]];
        [holder setBaseHidden:[contentView isHidden]];
        [self reapplyMessage:message controller:controller];
    }
}

+ (void)reapplyMessage:(id)message controller:(UIViewController *)controller
{
    OGSDKDecorationViews *holder = objc_getAssociatedObject(message, &OGSDKMessageKey);
    UIView *contentView = OGSDKContentViewForBinding(message);
    if (holder == nil || contentView == nil)
        return;
    NSDictionary *state = [holder state];
    id alpha = [state objectForKeyedSubscript:@"alpha"];
    if ([alpha isKindOfClass:[NSNumber class]])
    {
        CGFloat value = MIN(1.0f, MAX(0.0f, [alpha floatValue]));
        [contentView setAlpha:[holder baseAlpha] * value];
    }
    else
    {
        [contentView setAlpha:[holder baseAlpha]];
    }
    if ([holder baseHidden])
    {
        [contentView setHidden:YES];
        return;
    }
    id hidden = [state objectForKeyedSubscript:@"hidden"];
    if ([hidden respondsToSelector:@selector(boolValue)])
        [contentView setHidden:[hidden boolValue]];
    else
        [contentView setHidden:NO];
}

+ (void)applyMessage:(id)description toCell:(id)cell controller:(UIViewController *)controller
{
    if (![NSThread isMainThread] || ![description isKindOfClass:[NSDictionary class]])
        return;
    NSNumber *generation = [description objectForKeyedSubscript:@"sdk_generation"];
    int messageId = [[description objectForKeyedSubscript:@"message_id"] intValue];
    if (![OGPluginUIBridge validateMessageCell:cell controller:controller generation:generation messageId:messageId])
        return;
    UIView *contentView = OGSDKContentViewForBinding(cell);
    if (contentView == nil)
        return;
    [self resetMessage:cell controller:controller];
    OGSDKDecorationViews *holder = OGSDKHolderForView(cell, &OGSDKMessageKey, contentView);
    if (holder == nil)
        return;
    [holder setState:description];
    id boundItem = OGSDKCall0(cell, @"boundItem");
    id viewModel = OGSDKCall0(boundItem, @"viewModel");
    NSArray *textModelNames = @[ @"_textModel", @"_captionModel", @"_contactTextModel" ];
    id bubbleFontDescription = [description objectForKeyedSubscript:@"bubble_font"];
    UIFont *bubbleFont = OGSDKFontFromDescription(bubbleFontDescription);
    UIColor *textColor = OGSDKColorFromValue([description objectForKeyedSubscript:@"text_color"]);
    UIColor *linkColor = OGSDKColorFromValue([description objectForKeyedSubscript:@"link_color"]);
    for (NSString *name in textModelNames)
    {
        id modelObject = OGSDKIvarValue(viewModel, [name UTF8String]);
        if (modelObject == nil)
            continue;
        NSMutableDictionary *restore = [NSMutableDictionary dictionary];
        [restore setObject:modelObject forKeyedSubscript:@"model"];
        if ([modelObject isKindOfClass:[TGModernTextViewModel class]])
        {
            TGModernTextViewModel *model = modelObject;
            [restore setObject:model.font != NULL ? (__bridge id)model.font : [NSNull null] forKeyedSubscript:@"font"];
            [restore setObject:model.textColor != nil ? model.textColor : [NSNull null] forKeyedSubscript:@"text"];
            [restore setObject:model.linkColor != nil ? model.linkColor : [NSNull null] forKeyedSubscript:@"link"];
            if (bubbleFont != nil)
                model.font = (__bridge CTFontRef)bubbleFont;
            if (textColor != nil)
                model.textColor = textColor;
            if (linkColor != nil)
                model.linkColor = linkColor;
            [model refreshPluginColors];
        }
        else
        {
            id oldFont = nil;
            id oldText = nil;
            id oldLink = nil;
            if ([modelObject respondsToSelector:@selector(font)])
                oldFont = OGSDKCall0(modelObject, @"font");
            if ([modelObject respondsToSelector:@selector(textColor)])
                oldText = OGSDKCall0(modelObject, @"textColor");
            if ([modelObject respondsToSelector:@selector(linkColor)])
                oldLink = OGSDKCall0(modelObject, @"linkColor");
            [restore setObject:oldFont != nil ? oldFont : [NSNull null] forKeyedSubscript:@"font"];
            [restore setObject:oldText != nil ? oldText : [NSNull null] forKeyedSubscript:@"text"];
            [restore setObject:oldLink != nil ? oldLink : [NSNull null] forKeyedSubscript:@"link"];
            if (bubbleFont != nil && [modelObject respondsToSelector:@selector(setFont:)])
                ((void (*)(id, SEL, id))objc_msgSend)(modelObject, @selector(setFont:), bubbleFont);
            if (textColor != nil && [modelObject respondsToSelector:@selector(setTextColor:)])
                ((void (*)(id, SEL, id))objc_msgSend)(modelObject, @selector(setTextColor:), textColor);
            if (linkColor != nil && [modelObject respondsToSelector:@selector(setLinkColor:)])
                ((void (*)(id, SEL, id))objc_msgSend)(modelObject, @selector(setLinkColor:), linkColor);
            if ([modelObject respondsToSelector:@selector(refreshPluginColors)])
                ((void (*)(id, SEL))objc_msgSend)(modelObject, @selector(refreshPluginColors));
        }
        [[holder restores] addObject:restore];
    }
    id nameModelObject = OGSDKIvarValue(viewModel, "_nameModel");
    if (nameModelObject != nil)
    {
        UIFont *nameFont = OGSDKFontFromDescription([description objectForKeyedSubscript:@"name_font"]);
        id nameColorValue = [description objectForKeyedSubscript:@"name_color"];
        UIColor *nameColor = OGSDKColorFromValue(nameColorValue);
        if (nameColor == nil)
        {
            NSArray *gradient = OGSDKGradientFromValue([description objectForKeyedSubscript:@"name_gradient"]);
            if ([gradient count] != 0)
                nameColor = [gradient objectAtIndexedSubscript:0];
        }
        if (nameFont != nil || nameColor != nil)
        {
            NSMutableDictionary *restore = [NSMutableDictionary dictionary];
            [restore setObject:nameModelObject forKeyedSubscript:@"model"];
            if ([nameModelObject isKindOfClass:[TGModernTextViewModel class]])
            {
                TGModernTextViewModel *model = nameModelObject;
                [restore setObject:model.font != NULL ? (__bridge id)model.font : [NSNull null] forKeyedSubscript:@"font"];
                [restore setObject:model.textColor != nil ? model.textColor : [NSNull null] forKeyedSubscript:@"text"];
                [restore setObject:model.linkColor != nil ? model.linkColor : [NSNull null] forKeyedSubscript:@"link"];
                if (nameFont != nil)
                    model.font = (__bridge CTFontRef)nameFont;
                if (nameColor != nil)
                    model.textColor = nameColor;
                [model refreshPluginColors];
                [[holder restores] addObject:restore];
            }
        }
    }
    UIColor *backgroundColor = OGSDKColorFromValue([description objectForKeyedSubscript:@"background"]);
    if (backgroundColor != nil)
    {
        UIView *backdrop = [[UIView alloc] initWithFrame:[contentView bounds]];
        [backdrop setBackgroundColor:[backgroundColor colorWithAlphaComponent:0.18f]];
        [backdrop setUserInteractionEnabled:NO];
        [backdrop setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
        [contentView insertSubview:backdrop atIndex:0];
        [holder setBackdrop:backdrop];
    }
    id badge = [description objectForKeyedSubscript:@"badge"];
    if ([badge isKindOfClass:[NSString class]] && [badge length] != 0 && [holder container] != nil)
    {
        UILabel *label = OGSDKLabelInContainer([holder container]);
        [label setText:badge];
        CGRect bounds = [[holder container] bounds];
        [label setFrame:CGRectMake(MAX(bounds.size.width - 50.0f, 0.0f), 3.0f, 50.0f, 17.0f)];
        [holder setBadge:label];
    }
    id signature = [description objectForKeyedSubscript:@"signature"];
    if ([signature isKindOfClass:[NSString class]] && [signature length] != 0 && [holder container] != nil)
    {
        UILabel *label = OGSDKLabelInContainer([holder container]);
        [label setText:signature];
        [label setFont:[UIFont systemFontOfSize:9.0]];
        CGRect bounds = [[holder container] bounds];
        [label setFrame:CGRectMake(MAX(bounds.size.width - 50.0f, 0.0f), 21.0f, 50.0f, 14.0f)];
        [holder setSignature:label];
    }
    id avatarFrame = [description objectForKeyedSubscript:@"avatar_frame"];
    if (avatarFrame != nil)
    {
        id boundView = OGSDKCall0(boundItem, @"boundView");
        if ([boundView isKindOfClass:[UIView class]])
        {
            UIView *scene = OGSDKViewFromValue(avatarFrame, [boundView bounds].size);
            if (scene != nil)
            {
                [scene setFrame:[boundView bounds]];
                [scene setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
                [scene setUserInteractionEnabled:NO];
                [boundView addSubview:scene];
                NSMutableArray *overlays = [holder overlays];
                if (overlays == nil)
                {
                    overlays = [NSMutableArray array];
                    [holder setOverlays:overlays];
                }
                [overlays addObject:scene];
            }
        }
    }
    [self reapplyMessage:cell controller:controller];
}

+ (void)resetDialog:(id)cell
{
    if (![NSThread isMainThread] || cell == nil)
        return;
    if ([cell isKindOfClass:[TGDialogListCell class]])
    {
        [(TGDialogListCell *)cell setPluginDecorationNameColor:nil gradient:nil];
        [(TGDialogListCell *)cell setPluginDecorationNameFont:nil glow:nil shadow:nil];
        [(TGDialogListCell *)cell setPluginDecorationAccessoryWidth:0.0f];
        [(TGDialogListCell *)cell setPluginDecorationBadgeBackgroundActive:NO];
    }
    if ([cell isKindOfClass:[TGModernConversationTitleView class]])
        [(TGModernConversationTitleView *)cell setPluginNameDecorationColor:nil gradient:nil emojiView:nil];
    objc_setAssociatedObject(cell, &OGSDKDialogDescriptionKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    OGSDKDecorationCleanup(cell, &OGSDKDialogKey);
}

+ (void)applyDialog:(id)description toCell:(id)cell
{
    if (![NSThread isMainThread] || ![description isKindOfClass:[NSDictionary class]])
        return;
    NSNumber *generation = [description objectForKeyedSubscript:@"sdk_generation"];
    if (![OGPluginUIBridge validateDialogCell:cell generation:generation])
        return;
    [self resetDialog:cell];
    BOOL nameFeatures = NO;
    NSArray *nameFeatureKeys = @[ @"name_color", @"name_gradient", @"name_emoji", @"name_font", @"name_glow", @"name_shadow", @"name_effect", @"name_scale", @"clan_tag" ];
    for (NSString *key in nameFeatureKeys)
    {
        if ([description objectForKeyedSubscript:key] != nil)
        {
            nameFeatures = YES;
            break;
        }
    }
    UIColor *nameColor = OGSDKColorFromValue([description objectForKeyedSubscript:@"name_color"]);
    NSArray *gradient = OGSDKGradientFromValue([description objectForKeyedSubscript:@"name_gradient"]);
    UIView *emojiView = OGSDKNameEmojiViewFromValue([description objectForKeyedSubscript:@"name_emoji"]);
    if ([cell isKindOfClass:[TGModernConversationTitleView class]])
    {
        if (nameFeatures)
            [(TGModernConversationTitleView *)cell setPluginNameDecorationColor:nameColor gradient:gradient emojiView:emojiView];
    }
    else if ([cell isKindOfClass:[TGDialogListCell class]])
    {
        TGDialogListCell *dialogCell = cell;
        if (nameFeatures)
        {
            [dialogCell setPluginDecorationNameColor:nameColor gradient:gradient];
            CGFloat accessoryWidth = emojiView != nil ? 22.0f : 0.0f;
            id clanTag = [description objectForKeyedSubscript:@"clan_tag"];
            if ([clanTag isKindOfClass:[NSDictionary class]])
            {
                id text = [clanTag objectForKeyedSubscript:@"text"];
                if ([text isKindOfClass:[NSString class]] && [text length] != 0 && [text length] <= 32)
                {
                    CGSize size = [text sizeWithFont:[UIFont boldSystemFontOfSize:10.0]];
                    accessoryWidth += MIN(62.0f, size.width + 14.0f) + 4.0f;
                }
            }
            [dialogCell setPluginDecorationAccessoryWidth:accessoryWidth];
            UIFont *nameFont = OGSDKFontFromDescription([description objectForKeyedSubscript:@"name_font"]);
            if (nameFont == nil && [description objectForKeyedSubscript:@"name_scale"] != nil)
            {
                UIFont *baseFont = [dialogCell pluginDecorationBaseNameFont];
                CGFloat scale = [[description objectForKeyedSubscript:@"name_scale"] floatValue];
                scale = MIN(2.0f, MAX(0.5f, scale));
                CGFloat size = MIN(32.0f, MAX(9.0f, baseFont.pointSize * scale));
                nameFont = [UIFont fontWithName:baseFont.fontName size:size];
            }
            [dialogCell setPluginDecorationNameFont:nameFont glow:[description objectForKeyedSubscript:@"name_glow"] shadow:[description objectForKeyedSubscript:@"name_shadow"]];
            objc_setAssociatedObject(dialogCell, &OGSDKDialogDescriptionKey, description, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        UIView *contentView = [dialogCell contentView];
        OGSDKDecorationViews *holder = OGSDKHolderForView(dialogCell, &OGSDKDialogKey, contentView);
        if (holder != nil)
        {
            [holder setState:description];
            id backgroundScene = [description objectForKeyedSubscript:@"background_scene"];
            if (backgroundScene == nil)
                backgroundScene = [description objectForKeyedSubscript:@"background_image"];
            if (backgroundScene != nil)
            {
                UIView *backdrop = OGSDKViewFromValue(backgroundScene, [contentView bounds].size);
                if (backdrop != nil)
                {
                    [backdrop setFrame:[contentView bounds]];
                    [backdrop setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
                    [contentView insertSubview:backdrop atIndex:0];
                    [holder setBackdrop:backdrop];
                }
            }
            id avatarFrameDescription = [description objectForKeyedSubscript:@"avatar_frame"];
            if (avatarFrameDescription != nil)
            {
                CGRect avatarRect = [dialogCell pluginDecorationAvatarRect];
                CGSize avatarSize = avatarRect.size;
                if (avatarSize.width < 1.0f || avatarSize.height < 1.0f)
                    avatarSize = CGSizeMake(44.0f, 44.0f);
                UIView *avatarFrame = OGSDKViewFromValue(avatarFrameDescription, avatarSize);
                if (avatarFrame != nil)
                {
                    [avatarFrame setFrame:avatarRect];
                    [[holder container] addSubview:avatarFrame];
                    [holder setAvatarFrame:avatarFrame];
                }
            }
            if (emojiView != nil)
            {
                [[holder container] addSubview:emojiView];
                [holder setNameEmoji:emojiView];
            }
            id badgeImageDescription = [description objectForKeyedSubscript:@"badge_image"];
            if (badgeImageDescription != nil)
            {
                UIView *badgeImage = OGSDKViewFromValue(badgeImageDescription, CGSizeMake(22.0f, 22.0f));
                if (badgeImage != nil)
                {
                    [[holder container] addSubview:badgeImage];
                    [holder setBadgeImage:badgeImage];
                    [dialogCell setPluginDecorationBadgeBackgroundActive:YES];
                }
            }
            id badgeText = [description objectForKeyedSubscript:@"badge"];
            if ([badgeText isKindOfClass:[NSString class]] && [badgeText length] != 0)
            {
                UILabel *badgeLabel = OGSDKLabelInContainer([holder container]);
                [badgeLabel setText:badgeText];
                [holder setBadge:badgeLabel];
                [dialogCell setPluginDecorationBadgeBackgroundActive:YES];
            }
            id clanTag = [description objectForKeyedSubscript:@"clan_tag"];
            if ([clanTag isKindOfClass:[NSDictionary class]])
            {
                id text = [clanTag objectForKeyedSubscript:@"text"];
                if ([text isKindOfClass:[NSString class]] && [text length] != 0)
                {
                    UILabel *label = OGSDKLabelInContainer([holder container]);
                    [label setText:text];
                    [holder setSignature:label];
                }
            }
            id avatarRingDescription = [description objectForKeyedSubscript:@"avatar_ring"];
            id avatarShapeDescription = [description objectForKeyedSubscript:@"avatar_shape"];
            if (avatarRingDescription != nil || avatarShapeDescription != nil)
            {
                UIView *avatarView = [dialogCell pluginDecorationAvatarView];
                if (avatarView != nil)
                {
                    if ([holder avatarTarget] == nil)
                    {
                        [holder setAvatarTarget:avatarView];
                        [holder setPreviousAvatarMask:[[avatarView layer] mask]];
                    }
                    if (avatarShapeDescription != nil)
                    {
                        NSString *shape = nil;
                        CGFloat radius = 0.0f;
                        if ([avatarShapeDescription isKindOfClass:[NSDictionary class]])
                        {
                            shape = [avatarShapeDescription objectForKeyedSubscript:@"shape"];
                            id radiusValue = [avatarShapeDescription objectForKeyedSubscript:@"corner_radius"];
                            if (radiusValue == nil)
                                radiusValue = [avatarShapeDescription objectForKeyedSubscript:@"radius"];
                            radius = [radiusValue doubleValue];
                        }
                        else if ([avatarShapeDescription isKindOfClass:[NSString class]])
                        {
                            shape = avatarShapeDescription;
                        }
                        CAShapeLayer *mask = [CAShapeLayer layer];
                        [mask setFrame:[avatarView bounds]];
                        UIBezierPath *path = nil;
                        if ([shape isEqualToString:@"circle"] || (shape == nil && radius <= 0.0f))
                            path = [UIBezierPath bezierPathWithOvalInRect:[avatarView bounds]];
                        else
                            path = [UIBezierPath bezierPathWithRoundedRect:[avatarView bounds] cornerRadius:radius];
                        [mask setPath:path.CGPath];
                        [mask setFillColor:[UIColor blackColor].CGColor];
                        [[avatarView layer] setMask:mask];
                    }
                    if (avatarRingDescription != nil)
                    {
                        id ringValue = avatarRingDescription;
                        UIColor *ringColor = nil;
                        CGFloat ringWidth = 2.0f;
                        if ([ringValue isKindOfClass:[NSDictionary class]])
                        {
                            ringColor = OGSDKColorFromValue([ringValue objectForKeyedSubscript:@"color"]);
                            CGFloat width = [[ringValue objectForKeyedSubscript:@"width"] doubleValue];
                            if (width > 0.0f)
                                ringWidth = width;
                        }
                        else
                        {
                            ringColor = OGSDKColorFromValue(ringValue);
                        }
                        if (ringColor != nil)
                        {
                            CAShapeLayer *ring = [CAShapeLayer layer];
                            [ring setFrame:[avatarView bounds]];
                            CGPathRef path = CGPathRetain([UIBezierPath bezierPathWithOvalInRect:CGRectInset([avatarView bounds], ringWidth * 0.5f, ringWidth * 0.5f)].CGPath);
                            [ring setPath:path];
                            CGPathRelease(path);
                            [ring setFillColor:[UIColor clearColor].CGColor];
                            [ring setStrokeColor:ringColor.CGColor];
                            [ring setLineWidth:ringWidth];
                            [[avatarView layer] addSublayer:ring];
                            [holder setAvatarRing:ring];
                        }
                    }
                }
            }
            objc_setAssociatedObject(dialogCell, &OGSDKDialogDescriptionKey, description, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        OGSDKUpdateDialogLayout(dialogCell);
    }
}

+ (void)resetProfile:(id)controller
{
    if (![NSThread isMainThread])
        return;
    [OGPluginProfile resetController:controller];
    OGSDKDecorationCleanup(controller, &OGSDKProfileKey);
}

+ (void)applyProfile:(id)description toController:(UIViewController *)controller
{
    if (![NSThread isMainThread] || ![description isKindOfClass:[NSDictionary class]])
        return;
    NSNumber *generation = [description objectForKeyedSubscript:@"sdk_generation"];
    if (![OGPluginUIBridge validateProfileController:controller generation:generation])
        return;
    [self resetProfile:controller];
    id style = [description objectForKeyedSubscript:@"style"];
    if ([style isKindOfClass:[NSDictionary class]])
        [OGPluginProfile applyStyle:style toController:controller];
    if ([description objectForKeyedSubscript:@"avatar_frame"] != nil || [description objectForKeyedSubscript:@"name_emoji"] != nil || [description objectForKeyedSubscript:@"name_color"] != nil || [description objectForKeyedSubscript:@"name_gradient"] != nil)
    {
        NSArray *gradient = OGSDKGradientFromValue([description objectForKeyedSubscript:@"name_gradient"]);
        UIColor *color = OGSDKColorFromValue([description objectForKeyedSubscript:@"name_color"]);
        if (color == nil && [gradient count] != 0)
            color = [gradient objectAtIndexedSubscript:0];
        UIView *avatarFrame = OGSDKViewFromValue([description objectForKeyedSubscript:@"avatar_frame"], CGSizeMake(112.0f, 112.0f));
        UIView *nameEmoji = OGSDKViewFromValue([description objectForKeyedSubscript:@"name_emoji"], CGSizeMake(22.0f, 22.0f));
        [OGPluginProfile applyAvatarFrameView:avatarFrame nameEmojiView:nameEmoji nameColor:color gradient:gradient toController:controller];
    }
    id fields = [description objectForKeyedSubscript:@"fields"];
    id buttons = [description objectForKeyedSubscript:@"buttons"];
    [OGPluginProfile applyFields:fields buttons:buttons toController:controller];
    id rows = [description objectForKeyedSubscript:@"rows"];
    id order = [description objectForKeyedSubscript:@"profile_order"];
    id hiddenSections = [description objectForKeyedSubscript:@"hidden_sections"];
    [OGPluginProfile applyRows:rows order:order hiddenSections:hiddenSections toController:controller];
}

+ (void)updateProfile:(id)description toController:(UIViewController *)controller
{
    if (![NSThread isMainThread] || ![description isKindOfClass:[NSDictionary class]])
        return;
    NSNumber *generation = [description objectForKeyedSubscript:@"sdk_generation"];
    if (![OGPluginUIBridge validateProfileController:controller generation:generation])
        return;
    if ([description objectForKeyedSubscript:@"avatar_frame"] != nil || [description objectForKeyedSubscript:@"name_emoji"] != nil || [description objectForKeyedSubscript:@"name_color"] != nil || [description objectForKeyedSubscript:@"name_gradient"] != nil)
    {
        NSArray *gradient = OGSDKGradientFromValue([description objectForKeyedSubscript:@"name_gradient"]);
        UIColor *color = OGSDKColorFromValue([description objectForKeyedSubscript:@"name_color"]);
        if (color == nil && [gradient count] != 0)
            color = [gradient objectAtIndexedSubscript:0];
        UIView *avatarFrame = OGSDKViewFromValue([description objectForKeyedSubscript:@"avatar_frame"], CGSizeMake(112.0f, 112.0f));
        UIView *nameEmoji = OGSDKViewFromValue([description objectForKeyedSubscript:@"name_emoji"], CGSizeMake(22.0f, 22.0f));
        [OGPluginProfile applyAvatarFrameView:avatarFrame nameEmojiView:nameEmoji nameColor:color gradient:gradient toController:controller];
    }
    id buttons = [description objectForKeyedSubscript:@"buttons"];
    if (buttons != nil)
        [OGPluginProfile applyFields:nil buttons:buttons toController:controller];
    if ([description objectForKeyedSubscript:@"rows"] != nil || [description objectForKeyedSubscript:@"profile_order"] != nil || [description objectForKeyedSubscript:@"hidden_sections"] != nil)
        [OGPluginProfile applyRows:[description objectForKeyedSubscript:@"rows"] order:[description objectForKeyedSubscript:@"profile_order"] hiddenSections:[description objectForKeyedSubscript:@"hidden_sections"] toController:controller];
}

+ (void)installDialogBindings
{
    if (![NSThread isMainThread])
        return;
    static bool installed = false;
    if (installed)
        return;
    Class dialogClass = NSClassFromString(@"TGDialogListCell");
    if (dialogClass == Nil)
        return;
    installed = true;
    OGPluginUISwizzle(dialogClass, NSSelectorFromString(@"resetView:"), (IMP)OGSDKDialogResetView, &OGSDKDialogResetViewOriginal);
    OGPluginUISwizzle(dialogClass, NSSelectorFromString(@"prepareForReuse"), (IMP)OGSDKDialogPrepareForReuse, &OGSDKDialogPrepareForReuseOriginal);
    OGPluginUISwizzle(dialogClass, NSSelectorFromString(@"didMoveToWindow"), (IMP)OGSDKDialogDidMoveToWindow, &OGSDKDialogDidMoveToWindowOriginal);
    OGPluginUISwizzle(dialogClass, NSSelectorFromString(@"layoutSubviews"), (IMP)OGSDKDialogLayoutSubviews, &OGSDKDialogLayoutSubviewsOriginal);
    Class titleClass = NSClassFromString(@"TGModernConversationTitleView");
    if (titleClass != Nil)
    {
        OGPluginUISwizzle(titleClass, NSSelectorFromString(@"didMoveToWindow"), (IMP)OGSDKTitleDidMoveToWindow, &OGSDKTitleDidMoveToWindowOriginal);
        OGPluginUISwizzle(titleClass, NSSelectorFromString(@"setTitle:"), (IMP)OGSDKTitleSetTitle, &OGSDKTitleSetTitleOriginal);
    }
    UIWindow *window = [[UIApplication sharedApplication] keyWindow];
    if (window != nil)
        OGSDKRebindSubviews(window);
}

@end

#endif
