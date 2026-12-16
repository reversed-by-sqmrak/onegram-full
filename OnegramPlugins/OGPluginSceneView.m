#import "OGPluginSceneView.h"

#if OG_PLUGINS_AVAILABLE

#import <AVFoundation/AVFoundation.h>
#import <CoreImage/CoreImage.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

#import "../Telegraph/TGAnimatedStickerFrames.h"
#import "OGPluginSceneTicker.h"

extern bool OGPluginMusicSpectrumCopyBands(float *bands, int count);

static id OGSceneMutableCopy(id value)
{
    if ([value isKindOfClass:[NSDictionary class]])
    {
        NSMutableDictionary *result = [NSMutableDictionary dictionaryWithCapacity:[value count]];
        for (id key in value)
            [result setObject:OGSceneMutableCopy([value objectForKeyedSubscript:key]) forKeyedSubscript:key];
        return result;
    }
    if ([value isKindOfClass:[NSArray class]])
    {
        NSMutableArray *result = [NSMutableArray arrayWithCapacity:[value count]];
        for (id item in value)
            [result addObject:OGSceneMutableCopy(item)];
        return result;
    }
    return value;
}

static CGPoint OGScenePoint(id value)
{
    if ([value isKindOfClass:[NSValue class]])
        return [value CGPointValue];
    if ([value isKindOfClass:[NSArray class]] && [value count] >= 2)
        return CGPointMake([[value objectAtIndexedSubscript:0] doubleValue], [[value objectAtIndexedSubscript:1] doubleValue]);
    if ([value isKindOfClass:[NSDictionary class]])
        return CGPointMake([[value objectForKeyedSubscript:@"x"] doubleValue], [[value objectForKeyedSubscript:@"y"] doubleValue]);
    return CGPointZero;
}

static CGSize OGSceneSize(id value)
{
    if ([value isKindOfClass:[NSValue class]])
        return [value CGSizeValue];
    if ([value isKindOfClass:[NSArray class]] && [value count] >= 2)
        return CGSizeMake([[value objectAtIndexedSubscript:0] doubleValue], [[value objectAtIndexedSubscript:1] doubleValue]);
    if ([value isKindOfClass:[NSDictionary class]])
    {
        CGFloat width = [[value objectForKeyedSubscript:@"width"] doubleValue];
        CGFloat height = [[value objectForKeyedSubscript:@"height"] doubleValue];
        if (width == 0.0 && height == 0.0)
        {
            width = [[value objectForKeyedSubscript:@"w"] doubleValue];
            height = [[value objectForKeyedSubscript:@"h"] doubleValue];
        }
        return CGSizeMake(width, height);
    }
    return CGSizeZero;
}

static CGRect OGSceneRect(id value)
{
    if ([value isKindOfClass:[NSValue class]])
        return [value CGRectValue];
    if ([value isKindOfClass:[NSArray class]] && [value count] >= 4)
        return CGRectMake([[value objectAtIndexedSubscript:0] doubleValue], [[value objectAtIndexedSubscript:1] doubleValue], [[value objectAtIndexedSubscript:2] doubleValue], [[value objectAtIndexedSubscript:3] doubleValue]);
    if ([value isKindOfClass:[NSDictionary class]])
        return CGRectMake([[value objectForKeyedSubscript:@"x"] doubleValue], [[value objectForKeyedSubscript:@"y"] doubleValue], [[value objectForKeyedSubscript:@"width"] doubleValue], [[value objectForKeyedSubscript:@"height"] doubleValue]);
    return CGRectZero;
}

static CGRect OGSceneNodeFrame(NSDictionary *node)
{
    id frame = [node objectForKeyedSubscript:@"frame"];
    if (frame != nil)
        return OGSceneRect(frame);
    id bounds = [node objectForKeyedSubscript:@"bounds"];
    if (bounds != nil)
    {
        CGRect rect = OGSceneRect(bounds);
        CGPoint position = OGScenePoint([node objectForKeyedSubscript:@"position"]);
        rect.origin = position;
        return rect;
    }
    CGPoint origin = OGScenePoint([node objectForKeyedSubscript:@"position"]);
    CGSize size = OGSceneSize([node objectForKeyedSubscript:@"size"]);
    return CGRectMake(origin.x, origin.y, size.width, size.height);
}

static UIColor *OGSceneColor(id value)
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
    return nil;
}

static CGImageRef OGSceneCopyImageFromNode(NSDictionary *node)
{
    id value = [node objectForKeyedSubscript:@"image"];
    UIImage *image = nil;
    if ([value isKindOfClass:[NSData class]])
        image = [UIImage imageWithData:value];
    else if ([value isKindOfClass:[NSString class]])
        image = [UIImage imageWithContentsOfFile:value];
    if (image == nil)
    {
        id path = [node objectForKeyedSubscript:@"path"];
        if ([path isKindOfClass:[NSString class]])
            image = [UIImage imageWithContentsOfFile:path];
    }
    if (image == nil)
    {
        id asset = [node objectForKeyedSubscript:@"asset"];
        if ([asset isKindOfClass:[NSString class]])
            image = [UIImage imageWithContentsOfFile:asset];
    }
    if (image == nil)
        return NULL;
    return CGImageRetain(image.CGImage);
}

static CGImageRef OGSceneCopyFilteredImage(CGImageRef image, NSDictionary *node)
{
    id filters = [node objectForKeyedSubscript:@"filters"];
    if (![filters isKindOfClass:[NSArray class]] || [filters count] == 0)
        return CGImageRetain(image);
    BOOL blur = NO;
    CGFloat radius = 8.0f;
    for (id filter in filters)
    {
        if ([filter isKindOfClass:[NSString class]] && [filter isEqualToString:@"blur"])
            blur = YES;
        else if ([filter isKindOfClass:[NSDictionary class]])
        {
            id kind = [filter objectForKeyedSubscript:@"kind"];
            if (kind == nil)
                kind = [filter objectForKeyedSubscript:@"type"];
            if ([kind isKindOfClass:[NSString class]] && [kind isEqualToString:@"blur"])
                blur = YES;
            id filterRadius = [filter objectForKeyedSubscript:@"radius"];
            if ([filterRadius isKindOfClass:[NSNumber class]])
                radius = [filterRadius doubleValue];
        }
    }
    if (!blur)
        return CGImageRetain(image);
    id radiusValue = [node objectForKeyedSubscript:@"radius"];
    if ([radiusValue isKindOfClass:[NSNumber class]])
        radius = [radiusValue doubleValue];
    CIImage *input = [CIImage imageWithCGImage:image];
    CIFilter *filter = [CIFilter filterWithName:@"CIGaussianBlur"];
    if (filter == nil)
        return CGImageRetain(image);
    [filter setValue:input forKey:kCIInputImageKey];
    [filter setValue:@(radius) forKey:@"inputRadius"];
    CIImage *output = [filter outputImage];
    if (output == nil)
        return CGImageRetain(image);
    CIContext *context = [CIContext contextWithOptions:nil];
    CGImageRef result = [context createCGImage:output fromRect:[input extent]];
    if (result == NULL)
        return CGImageRetain(image);
    return result;
}

static CGPathRef OGSceneCopyShapePath(NSDictionary *node, CGRect bounds)
{
    NSString *shape = [node objectForKeyedSubscript:@"shape"];
    if (![shape isKindOfClass:[NSString class]])
        shape = @"rectangle";
    CGPathRef path;
    if ([shape isEqualToString:@"circle"])
    {
        path = CGPathRetain([UIBezierPath bezierPathWithOvalInRect:bounds].CGPath);
    }
    else if ([shape isEqualToString:@"roundrect"])
    {
        CGFloat radius = [[node objectForKeyedSubscript:@"corner_radius"] doubleValue];
        if (radius <= 0.0)
            radius = [[node objectForKeyedSubscript:@"radius"] doubleValue];
        if (radius <= 0.0)
            radius = MIN(bounds.size.width, bounds.size.height) * 0.2f;
        path = CGPathRetain([UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:radius].CGPath);
    }
    else
    {
        path = CGPathRetain([UIBezierPath bezierPathWithRect:bounds].CGPath);
    }
    return path;
}

static NSString *OGSceneAnimationKeyPath(NSString *property)
{
    if ([property isEqualToString:@"rotation"] || [property isEqualToString:@"rotate"] || [property isEqualToString:@"spin"])
        return @"transform.rotation.z";
    if ([property isEqualToString:@"scale"])
        return @"transform.scale";
    if ([property isEqualToString:@"opacity"])
        return @"opacity";
    if ([property isEqualToString:@"x"] || [property isEqualToString:@"position.x"])
        return @"position.x";
    if ([property isEqualToString:@"y"] || [property isEqualToString:@"position.y"])
        return @"position.y";
    if ([property isEqualToString:@"width"] || [property isEqualToString:@"bounds.size.width"])
        return @"bounds.size.width";
    if ([property isEqualToString:@"height"] || [property isEqualToString:@"bounds.size.height"] || [property isEqualToString:@"frame.bounds.size.height"])
        return @"bounds.size.height";
    if ([property isEqualToString:@"frame.position"])
        return @"position";
    if ([property isEqualToString:@"frame.bounds"])
        return @"bounds";
    return property;
}

static BOOL OGSceneAnimationKeyPathSupported(NSString *keyPath)
{
    return [keyPath isEqualToString:@"transform.rotation.z"] ||
        [keyPath isEqualToString:@"transform.scale"] ||
        [keyPath isEqualToString:@"opacity"] ||
        [keyPath isEqualToString:@"position.x"] ||
        [keyPath isEqualToString:@"position.y"] ||
        [keyPath isEqualToString:@"bounds.size.width"] ||
        [keyPath isEqualToString:@"bounds.size.height"] ||
        [keyPath isEqualToString:@"position"] ||
        [keyPath isEqualToString:@"bounds"];
}

static id OGSceneAnimationValue(id value, NSString *keyPath)
{
    if (value != nil && ([keyPath hasSuffix:@"rotation.z"] || [keyPath isEqualToString:@"transform.rotation.z"]))
    {
        if ([value isKindOfClass:[NSNumber class]])
        {
            CGFloat degrees = [value doubleValue];
            return @(degrees * (CGFloat)M_PI / 180.0f);
        }
    }
    return value;
}

static float OGSceneAnimationProgress(NSDictionary *animation, double time)
{
    double duration = [[animation objectForKeyedSubscript:@"duration"] doubleValue];
    if (duration <= 0.0)
        duration = 1.0;
    double begin = [[animation objectForKeyedSubscript:@"at"] doubleValue];
    if (begin == 0.0)
        begin = [[animation objectForKeyedSubscript:@"start"] doubleValue];
    double local = time - begin;
    if (local < 0.0)
        local = 0.0;
    BOOL autoreverse = [[animation objectForKeyedSubscript:@"autoreverse"] boolValue];
    double period = autoreverse ? duration * 2.0 : duration;
    id repeat = [animation objectForKeyedSubscript:@"repeat"];
    BOOL forever = NO;
    double repeatCount = 1.0;
    if ([repeat isKindOfClass:[NSNumber class]])
        repeatCount = [repeat doubleValue];
    else if ([repeat isKindOfClass:[NSString class]] && [repeat isEqualToString:@"forever"])
        forever = YES;
    if ([[animation objectForKeyedSubscript:@"forever"] boolValue])
        forever = YES;
    if (!forever && repeatCount > 0.0 && local > period * repeatCount)
        local = period * repeatCount;
    double phase = fmod(local, period);
    if (autoreverse && phase > duration)
        phase = period - phase;
    return (float)(phase / duration);
}

static void OGSceneApplyAnimationsAtTime(CALayer *layer, id animations, double time)
{
    if (![animations isKindOfClass:[NSArray class]])
        return;
    for (NSDictionary *animation in animations)
    {
        if (![animation isKindOfClass:[NSDictionary class]])
            continue;
        NSString *property = [animation objectForKeyedSubscript:@"property"];
        if (![property isKindOfClass:[NSString class]])
            continue;
        NSString *keyPath = OGSceneAnimationKeyPath(property);
        if (!OGSceneAnimationKeyPathSupported(keyPath))
            continue;
        id from = [animation objectForKeyedSubscript:@"from"];
        if (from == nil)
            from = [animation objectForKeyedSubscript:@"value"];
        id to = [animation objectForKeyedSubscript:@"to"];
        if (to == nil)
            to = [animation objectForKeyedSubscript:@"end"];
        if (from == nil && to == nil)
            continue;
        id startValue = OGSceneAnimationValue(from != nil ? from : to, keyPath);
        id endValue = OGSceneAnimationValue(to != nil ? to : from, keyPath);
        float progress = OGSceneAnimationProgress(animation, time);
        id value = startValue;
        if ([startValue isKindOfClass:[NSNumber class]] && [endValue isKindOfClass:[NSNumber class]])
        {
            double start = [startValue doubleValue];
            double end = [endValue doubleValue];
            value = @(start + (end - start) * progress);
        }
        else if (endValue != nil)
        {
            value = progress > 0.5f ? endValue : startValue;
        }
        [layer setValue:value forKeyPath:keyPath];
    }
}

static void OGSceneApplyAnimations(CALayer *layer, id animations)
{
    if (![animations isKindOfClass:[NSArray class]])
        return;
    for (NSDictionary *animation in animations)
    {
        if (![animation isKindOfClass:[NSDictionary class]])
            continue;
        NSString *property = [animation objectForKeyedSubscript:@"property"];
        if (![property isKindOfClass:[NSString class]])
            continue;
        NSString *keyPath = OGSceneAnimationKeyPath(property);
        if (!OGSceneAnimationKeyPathSupported(keyPath))
            continue;
        id from = [animation objectForKeyedSubscript:@"from"];
        if (from == nil)
            from = [animation objectForKeyedSubscript:@"value"];
        id to = [animation objectForKeyedSubscript:@"to"];
        if (to == nil)
            to = [animation objectForKeyedSubscript:@"end"];
        if (from == nil && to == nil)
            continue;
        CABasicAnimation *basic = [CABasicAnimation animationWithKeyPath:keyPath];
        basic.fromValue = OGSceneAnimationValue(from != nil ? from : to, keyPath);
        basic.toValue = OGSceneAnimationValue(to != nil ? to : from, keyPath);
        double duration = [[animation objectForKeyedSubscript:@"duration"] doubleValue];
        if (duration <= 0.0)
            duration = 1.0;
        basic.duration = duration;
        double begin = [[animation objectForKeyedSubscript:@"at"] doubleValue];
        if (begin == 0.0)
            begin = [[animation objectForKeyedSubscript:@"start"] doubleValue];
        basic.beginTime = begin;
        basic.autoreverses = [[animation objectForKeyedSubscript:@"autoreverse"] boolValue];
        id repeat = [animation objectForKeyedSubscript:@"repeat"];
        if ([repeat isKindOfClass:[NSNumber class]])
            basic.repeatCount = [repeat floatValue];
        else if ([repeat isKindOfClass:[NSString class]] && [repeat isEqualToString:@"forever"])
            basic.repeatCount = HUGE_VALF;
        if ([[animation objectForKeyedSubscript:@"forever"] boolValue])
            basic.repeatCount = HUGE_VALF;
        basic.fillMode = kCAFillModeBoth;
        basic.removedOnCompletion = NO;
        [layer addAnimation:basic forKey:property];
    }
}

@implementation OGPluginSceneView

+ (id)textWidthForDescription:(id)description
{
    if (![description isKindOfClass:[NSDictionary class]])
        return @0;
    id text = [description objectForKeyedSubscript:@"text"];
    if (![text isKindOfClass:[NSString class]])
        return @0;
    double fontSize = [[description objectForKeyedSubscript:@"font_size"] doubleValue];
    if (fontSize <= 0.0)
        fontSize = 17.0;
    UIFont *font = nil;
    id fontName = [description objectForKeyedSubscript:@"font"];
    if ([fontName isKindOfClass:[NSString class]])
        font = [UIFont fontWithName:fontName size:fontSize];
    if (font == nil)
        font = [UIFont systemFontOfSize:fontSize];
    CGSize size = [text sizeWithFont:font];
    return @(size.width);
}

+ (OGPluginSceneView *)viewWithDescription:(id)description
{
    if (![description isKindOfClass:[NSDictionary class]])
        return nil;
    return [[self alloc] initWithDescription:description];
}

- (instancetype)initWithDescription:(id)description
{
    self = [super initWithFrame:CGRectZero];
    if (self == nil)
        return nil;
    self.backgroundColor = [UIColor clearColor];
    self.opaque = NO;
    self.userInteractionEnabled = NO;
    self->_sceneDescription = OGSceneMutableCopy(description);
    [self initializeScene];
    return self;
}

- (void)initializeScene
{
    self->_animatedEntries = [NSMutableArray array];
    self->_emitters = [NSMutableArray array];
    self->_dynamicEntries = [NSMutableArray array];
    self->_spectrumEntries = [NSMutableArray array];
    self->_backdropEntries = [NSMutableArray array];
    self->_videoEntries = [NSMutableArray array];
    self->_generation = 1;
    self->_needsPlayback = 1;
    CALayer *root = [CALayer layer];
    root.anchorPoint = CGPointZero;
    root.position = CGPointZero;
    CGSize size = OGSceneSize([self->_sceneDescription objectForKeyedSubscript:@"size"]);
    if (size.width < 1.0  || size.height < 1.0)
        size = CGSizeMake(1.0, 1.0);
    root.bounds = CGRectMake(0.0, 0.0, size.width, size.height);
    root.speed = 0.0;
    root.masksToBounds = YES;
    root.actions = @{ @"bounds": [NSNull null], @"position": [NSNull null], @"contents": [NSNull null], @"opacity": [NSNull null], @"transform": [NSNull null] };
    UIColor *background = OGSceneColor([self->_sceneDescription objectForKeyedSubscript:@"backgroundColor"]);
    if (background != nil)
        root.backgroundColor = background.CGColor;
    self->_sceneRoot = root;
    [self.layer addSublayer:root];
    OGSceneApplyAnimations(root, [self->_sceneDescription objectForKeyedSubscript:@"animations"]);
    id layers = [self->_sceneDescription objectForKeyedSubscript:@"layers"];
    if ([layers isKindOfClass:[NSArray class]])
        [self buildNodes:layers parent:root origin:CGPointZero];
    else if ([self->_sceneDescription objectForKeyedSubscript:@"kind"] != nil)
        [self buildNodes:@[ self->_sceneDescription ] parent:root origin:CGPointZero];
    else if ([[self->_sceneDescription objectForKeyedSubscript:@"children"] isKindOfClass:[NSArray class]])
        [self buildNodes:[self->_sceneDescription objectForKeyedSubscript:@"children"] parent:root origin:CGPointZero];
}

- (void)clearScene
{
    NSArray *oldVideoEntries = [self->_videoEntries copy];
    for (NSDictionary *entry in oldVideoEntries)
    {
        id observer = [entry objectForKeyedSubscript:@"observer"];
        if (observer != nil)
            [[NSNotificationCenter defaultCenter] removeObserver:observer];
        AVPlayer *player = [entry objectForKeyedSubscript:@"player"];
        [player pause];
    }
    for (CALayer *sublayer in [self->_sceneRoot.sublayers copy])
        [sublayer removeFromSuperlayer];
    [self->_sceneRoot removeAllAnimations];
    [self->_animatedEntries removeAllObjects];
    [self->_emitters removeAllObjects];
    [self->_dynamicEntries removeAllObjects];
    [self->_spectrumEntries removeAllObjects];
    [self->_backdropEntries removeAllObjects];
    [self->_videoEntries removeAllObjects];
}

- (char)updateDescription:(id)description
{
    if (![description isKindOfClass:[NSDictionary class]])
        return 0;
    id normalized = OGSceneMutableCopy(description);
    if ([normalized isEqual:self->_sceneDescription])
        return 0;
    self->_sceneDescription = normalized;
    [self clearScene];
    CGSize size = OGSceneSize([self->_sceneDescription objectForKeyedSubscript:@"size"]);
    if (size.width < 1.0 || size.height < 1.0)
        size = CGSizeMake(1.0, 1.0);
    self->_sceneRoot.bounds = CGRectMake(0.0, 0.0, size.width, size.height);
    self->_sceneRoot.transform = CATransform3DIdentity;
    self->_sceneRoot.speed = 0.0;
    self->_sceneRoot.timeOffset = 0.0;
    self->_sceneRoot.beginTime = 0.0;
    UIColor *background = OGSceneColor([self->_sceneDescription objectForKeyedSubscript:@"backgroundColor"]);
    self->_sceneRoot.backgroundColor = background != nil ? background.CGColor : NULL;
    OGSceneApplyAnimations(self->_sceneRoot, [self->_sceneDescription objectForKeyedSubscript:@"animations"]);
    id layers = [self->_sceneDescription objectForKeyedSubscript:@"layers"];
    if ([layers isKindOfClass:[NSArray class]])
        [self buildNodes:layers parent:self->_sceneRoot origin:CGPointZero];
    else if ([self->_sceneDescription objectForKeyedSubscript:@"kind"] != nil)
        [self buildNodes:@[ self->_sceneDescription ] parent:self->_sceneRoot origin:CGPointZero];
    [self setNeedsLayout];
    return 1;
}

- (void)updateNodes:(id)oldNodes withNodes:(id)newNodes layers:(id)layers
{
    if (![oldNodes isKindOfClass:[NSArray class]] || ![newNodes isKindOfClass:[NSArray class]] || ![layers isKindOfClass:[NSArray class]])
        return;
    NSUInteger count = MIN([newNodes count], [layers count]);
    for (NSUInteger index = 0; index < count; index++)
    {
        id node = [newNodes objectAtIndexedSubscript:index];
        id layer = [layers objectAtIndexedSubscript:index];
        if (![node isKindOfClass:[NSDictionary class]] || ![layer isKindOfClass:[CALayer class]])
            continue;
        CALayer *target = layer;
        CGRect frame = OGSceneNodeFrame(node);
        [target setFrame:frame];
        id opacity = [node objectForKeyedSubscript:@"opacity"];
        if ([opacity isKindOfClass:[NSNumber class]])
            [target setOpacity:[opacity floatValue]];
        [target setHidden:[[node objectForKeyedSubscript:@"hidden"] boolValue]];
        id kind = [node objectForKeyedSubscript:@"kind"];
        if ([kind isKindOfClass:[NSString class]] && [kind isEqualToString:@"image"])
        {
            id oldNode = [oldNodes objectAtIndexedSubscript:index];
            id oldPath = [oldNode isKindOfClass:[NSDictionary class]] ? [oldNode objectForKeyedSubscript:@"path"] : nil;
            id newPath = [node objectForKeyedSubscript:@"path"];
            if (oldPath != newPath)
                [self prepareBitmap:node layer:target frame:frame];
        }
        id children = [node objectForKeyedSubscript:@"children"];
        if (![children isKindOfClass:[NSArray class]])
            children = [node objectForKeyedSubscript:@"layers"];
        id oldChildren = [[oldNodes objectAtIndexedSubscript:index] isKindOfClass:[NSDictionary class]] ? [[oldNodes objectAtIndexedSubscript:index] objectForKeyedSubscript:@"children"] : nil;
        if ([children isKindOfClass:[NSArray class]] && [target isKindOfClass:[CALayer class]])
            [self updateNodes:oldChildren withNodes:children layers:[target sublayers]];
    }
}

- (void)applyAnimations:(id)animations layer:(CALayer *)layer origin:(CGPoint)origin
{
    OGSceneApplyAnimations(layer, animations);
}

- (void)prepareBitmap:(id)node layer:(CALayer *)layer frame:(CGRect)frame
{
    if (![node isKindOfClass:[NSDictionary class]] || layer == nil)
        return;
    CGImageRef image = OGSceneCopyImageFromNode(node);
    if (image == NULL)
        return;
    CGImageRef filtered = OGSceneCopyFilteredImage(image, node);
    CGImageRelease(image);
    if (filtered != NULL)
    {
        layer.contents = (__bridge id)filtered;
        CGImageRelease(filtered);
    }
    id fit = [node objectForKeyedSubscript:@"fit"];
    if ([fit isKindOfClass:[NSString class]])
    {
        if ([fit isEqualToString:@"cover"])
            layer.contentsGravity = kCAGravityResizeAspectFill;
        else if ([fit isEqualToString:@"contain"])
            layer.contentsGravity = kCAGravityResizeAspect;
        else
            layer.contentsGravity = kCAGravityResize;
    }
    if ([[node objectForKeyedSubscript:@"pixelated"] boolValue])
        layer.magnificationFilter = kCAFilterNearest;
    id corner = [node objectForKeyedSubscript:@"corner_radius"];
    if ([corner isKindOfClass:[NSNumber class]])
    {
        layer.cornerRadius = [corner doubleValue];
        layer.masksToBounds = YES;
    }
}

- (void)prepareMesh:(id)node layer:(CALayer *)layer frame:(CGRect)frame
{
    if (![node isKindOfClass:[NSDictionary class]] || layer == nil)
        return;
    id mesh = [node objectForKeyedSubscript:@"mesh_image"];
    NSMutableDictionary *bitmapNode = [node mutableCopy];
    if (mesh != nil)
        [bitmapNode setObject:mesh forKeyedSubscript:@"image"];
    [self prepareBitmap:bitmapNode layer:layer frame:frame];
}

- (void)prepareAnimation:(id)node
{
    if (![node isKindOfClass:[NSMutableDictionary class]])
        return;
    id path = [node objectForKeyedSubscript:@"path"];
    if (![path isKindOfClass:[NSString class]] || [path length] == 0)
        return;
    CGRect frame = OGSceneNodeFrame(node);
    if (CGRectIsEmpty(frame))
    {
        CALayer *layer = [node objectForKeyedSubscript:@"layer"];
        if (layer != nil)
            frame = layer.bounds;
    }
    TGAnimatedStickerTier tier = TGAnimatedStickerCurrentTier();
    CGFloat scale = [[UIScreen mainScreen] scale];
    CGFloat longest = MAX(frame.size.width, frame.size.height) * scale;
    CGFloat maximumSide = (CGFloat)tier.maximumPixelSide;
    if (maximumSide < 1.0f)
        maximumSide = 384.0f;
    if (longest > maximumSide)
        longest = maximumSide;
    CGFloat aspect = longest / MAX(MAX(frame.size.width, frame.size.height), 1.0f);
    unsigned int pixelWidth = (unsigned int)MAX(floorf((float)(frame.size.width * aspect)), 1.0f);
    unsigned int pixelHeight = (unsigned int)MAX(floorf((float)(frame.size.height * aspect)), 1.0f);
    NSString *key = [NSString stringWithFormat:@"%@:%ux%u", path, pixelWidth, pixelHeight];
    TGAnimatedStickerFrames *frames = [TGAnimatedStickerFrames framesWithKey:key filePath:path pixelSize:CGSizeMake(pixelWidth, pixelHeight)];
    if (frames == nil)
        return;
    [node setObject:frames forKeyedSubscript:@"frames"];
    [node setObject:@0 forKeyedSubscript:@"index"];
    [node setObject:@0.0 forKeyedSubscript:@"elapsed"];
    [self requestFrame:node index:0 poster:YES];
    unsigned int generation = self->_generation;
    __weak OGPluginSceneView *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        [frames renderRemainingFramesCancelled:^bool
        {
            OGPluginSceneView *strongSelf = weakSelf;
            return strongSelf == nil || strongSelf->_generation != generation;
        }];
    });
}

- (void)requestFrame:(id)node index:(unsigned int)index poster:(char)poster
{
    if (![node isKindOfClass:[NSMutableDictionary class]])
        return;
    id busy = [node objectForKeyedSubscript:@"busy"];
    if ([busy boolValue])
        return;
    id frames = [node objectForKeyedSubscript:@"frames"];
    if (frames == nil)
        return;
    [node setObject:@YES forKeyedSubscript:@"busy"];
    unsigned int generation = self->_generation;
    __weak OGPluginSceneView *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        CGImageRef image = poster ? [frames copyPosterImage] : [frames copyImageForFrame:index];
        NSUInteger frameCount = [frames frameCount];
        dispatch_async(dispatch_get_main_queue(), ^
        {
            OGPluginSceneView *strongSelf = weakSelf;
            if (strongSelf == nil || strongSelf->_generation != generation)
            {
                if (image != NULL)
                    CGImageRelease(image);
                return;
            }
            if ([[node objectForKeyedSubscript:@"frames"] isEqual:frames])
            {
                CALayer *layer = [node objectForKeyedSubscript:@"layer"];
                if (image != NULL)
                {
                    if ([layer isKindOfClass:[CALayer class]])
                        layer.contents = (__bridge id)image;
                    CGImageRelease(image);
                }
                [node setObject:@NO forKeyedSubscript:@"busy"];
                [node setObject:@(frameCount) forKeyedSubscript:@"count"];
                [node setObject:@(index) forKeyedSubscript:@"index"];
            }
            else if (image != NULL)
            {
                CGImageRelease(image);
            }
        });
    });
}

- (void)buildNodes:(id)nodes parent:(CALayer *)parent origin:(CGPoint)origin
{
    if (![nodes isKindOfClass:[NSArray class]] || parent == nil)
        return;
    for (id item in nodes)
    {
        if (![item isKindOfClass:[NSMutableDictionary class]])
            continue;
        NSMutableDictionary *node = item;
        NSString *kind = [node objectForKeyedSubscript:@"kind"];
        if (![kind isKindOfClass:[NSString class]])
        {
            if ([node objectForKeyedSubscript:@"path"] != nil || [node objectForKeyedSubscript:@"image"] != nil)
                kind = @"image";
            else if ([node objectForKeyedSubscript:@"children"] != nil || [node objectForKeyedSubscript:@"layers"] != nil)
                kind = @"group";
            else
                kind = @"shape";
        }
        CGRect frame = OGSceneNodeFrame(node);
        frame.origin.x += origin.x;
        frame.origin.y += origin.y;
        if (CGRectIsEmpty(frame) && ([kind isEqualToString:@"group"] || [kind isEqualToString:@"composite"]))
            frame = parent.bounds;
        CALayer *layer = nil;
        BOOL animatedImage = NO;
        if ([kind isEqualToString:@"shape"])
        {
            CAShapeLayer *shapeLayer = [CAShapeLayer layer];
            shapeLayer.frame = frame;
            CGPathRef path = OGSceneCopyShapePath(node, shapeLayer.bounds);
            shapeLayer.path = path;
            CGPathRelease(path);
            UIColor *fill = OGSceneColor([node objectForKeyedSubscript:@"fill"]);
            if (fill == nil)
                fill = OGSceneColor([node objectForKeyedSubscript:@"fillColor"]);
            shapeLayer.fillColor = fill != nil ? fill.CGColor : [UIColor clearColor].CGColor;
            UIColor *stroke = OGSceneColor([node objectForKeyedSubscript:@"stroke"]);
            if (stroke == nil)
                stroke = OGSceneColor([node objectForKeyedSubscript:@"strokeColor"]);
            id strokeColors = [node objectForKeyedSubscript:@"stroke_colors"];
            if (stroke == nil && [strokeColors isKindOfClass:[NSArray class]] && [strokeColors count] != 0)
                stroke = OGSceneColor([strokeColors objectAtIndexedSubscript:0]);
            shapeLayer.strokeColor = stroke != nil ? stroke.CGColor : [UIColor clearColor].CGColor;
            id strokeWidth = [node objectForKeyedSubscript:@"stroke_width"];
            if (strokeWidth == nil)
                strokeWidth = [node objectForKeyedSubscript:@"lineWidth"];
            shapeLayer.lineWidth = [strokeWidth doubleValue];
            layer = shapeLayer;
        }
        else if ([kind isEqualToString:@"text"])
        {
            CATextLayer *textLayer = [CATextLayer layer];
            textLayer.frame = frame;
            textLayer.string = [node objectForKeyedSubscript:@"text"];
            double fontSize = [[node objectForKeyedSubscript:@"font_size"] doubleValue];
            if (fontSize <= 0.0)
                fontSize = 17.0;
            textLayer.fontSize = fontSize;
            UIColor *color = OGSceneColor([node objectForKeyedSubscript:@"color"]);
            if (color == nil)
                color = OGSceneColor([node objectForKeyedSubscript:@"text_color"]);
            if (color == nil)
                color = [UIColor whiteColor];
            textLayer.foregroundColor = color.CGColor;
            NSString *align = [node objectForKeyedSubscript:@"align"];
            if ([align isKindOfClass:[NSString class]])
            {
                if ([align isEqualToString:@"left"])
                    textLayer.alignmentMode = kCAAlignmentLeft;
                else if ([align isEqualToString:@"right"])
                    textLayer.alignmentMode = kCAAlignmentRight;
                else
                    textLayer.alignmentMode = kCAAlignmentCenter;
            }
            textLayer.contentsScale = [[UIScreen mainScreen] scale];
            layer = textLayer;
        }
        else if ([kind isEqualToString:@"gradient"])
        {
            CAGradientLayer *gradient = [CAGradientLayer layer];
            gradient.frame = frame;
            NSMutableArray *colors = [NSMutableArray array];
            id colorValues = [node objectForKeyedSubscript:@"colors"];
            if ([colorValues isKindOfClass:[NSArray class]])
            {
                for (id value in colorValues)
                {
                    UIColor *color = OGSceneColor(value);
                    if (color != nil)
                        [colors addObject:(id)color.CGColor];
                }
            }
            gradient.colors = colors;
            id locations = [node objectForKeyedSubscript:@"locations"];
            if ([locations isKindOfClass:[NSArray class]])
                gradient.locations = locations;
            if ([[node objectForKeyedSubscript:@"mode"] isEqualToString:@"linear"])
            {
                gradient.startPoint = CGPointMake(0.0, 0.0);
                gradient.endPoint = CGPointMake(1.0, 0.0);
            }
            layer = gradient;
        }
        else if ([kind isEqualToString:@"particles"] || [kind isEqualToString:@"emitter"])
        {
            CAEmitterLayer *emitter = [CAEmitterLayer layer];
            emitter.frame = frame;
            emitter.emitterShape = kCAEmitterLayerRectangle;
            emitter.emitterMode = kCAEmitterLayerSurface;
            emitter.emitterPosition = CGPointMake(frame.size.width * 0.5f, frame.size.height * 0.5f);
            emitter.emitterSize = frame.size;
            emitter.renderMode = kCAEmitterLayerAdditive;
            emitter.birthRate = 0.0f;
            NSMutableArray *cells = [NSMutableArray array];
            NSMutableArray *colorValuesList = [NSMutableArray array];
            id colorValues = [node objectForKeyedSubscript:@"colors"];
            if ([colorValues isKindOfClass:[NSArray class]])
            {
                for (id value in colorValues)
                {
                    UIColor *color = OGSceneColor(value);
                    if (color != nil)
                        [colorValuesList addObject:color];
                }
            }
            if ([colorValuesList count] == 0)
            {
                UIColor *color = OGSceneColor([node objectForKeyedSubscript:@"color"]);
                [colorValuesList addObject:color != nil ? color : [UIColor whiteColor]];
            }
            NSMutableArray *sprites = [NSMutableArray array];
            id spriteValues = [node objectForKeyedSubscript:@"sprites"];
            if ([spriteValues isKindOfClass:[NSArray class]])
            {
                for (id sprite in spriteValues)
                {
                    if ([sprite isKindOfClass:[NSDictionary class]])
                        [sprites addObject:sprite];
                }
            }
            if ([sprites count] == 0)
                [sprites addObject:node];
            for (NSMutableDictionary *sprite in sprites)
            {
                CGImageRef image = OGSceneCopyImageFromNode(sprite);
                CAEmitterCell *cell = [CAEmitterCell emitterCell];
                cell.birthRate = [[node objectForKeyedSubscript:@"birth_rate"] floatValue];
                if (cell.birthRate <= 0.0f)
                    cell.birthRate = 20.0f;
                cell.lifetime = [[node objectForKeyedSubscript:@"lifetime"] floatValue];
                if (cell.lifetime <= 0.0f)
                    cell.lifetime = 4.0f;
                cell.velocity = [[node objectForKeyedSubscript:@"velocity"] floatValue];
                if (cell.velocity <= 0.0f)
                    cell.velocity = 25.0f;
                cell.velocityRange = [[node objectForKeyedSubscript:@"spread"] floatValue];
                cell.scale = [[node objectForKeyedSubscript:@"particle_scale"] floatValue];
                if (cell.scale <= 0.0f)
                    cell.scale = 1.0f;
                cell.spin = [[node objectForKeyedSubscript:@"particle_spin"] floatValue];
                cell.emissionRange = (CGFloat)M_PI * 2.0f;
                cell.yAcceleration = [[node objectForKeyedSubscript:@"gravity"] floatValue];
                if (image != NULL)
                {
                    cell.contents = (__bridge id)image;
                    CGImageRelease(image);
                }
                cell.color = [[colorValuesList objectAtIndexedSubscript:0] CGColor];
                [cells addObject:cell];
            }
            emitter.emitterCells = cells;
            [self->_emitters addObject:emitter];
            layer = emitter;
        }
        else if ([kind isEqualToString:@"spectrum"])
        {
            CALayer *container = [CALayer layer];
            container.frame = frame;
            NSUInteger barCount = 16;
            id barsValue = [node objectForKeyedSubscript:@"bars"];
            if ([barsValue isKindOfClass:[NSNumber class]])
                barCount = MAX(1, (NSUInteger)[barsValue unsignedIntegerValue]);
            else if ([barsValue isKindOfClass:[NSArray class]])
                barCount = MAX(1, [barsValue count]);
            else if ([node objectForKeyedSubscript:@"count"] != nil)
                barCount = MAX(1, (NSUInteger)[[node objectForKeyedSubscript:@"count"] unsignedIntegerValue]);
            if (barCount > 64)
                barCount = 64;
            NSMutableArray *bars = [NSMutableArray arrayWithCapacity:barCount];
            UIColor *color = OGSceneColor([node objectForKeyedSubscript:@"color"]);
            if (color == nil)
                color = [UIColor whiteColor];
            CGFloat width = frame.size.width / (CGFloat)barCount;
            for (NSUInteger index = 0; index < barCount; index++)
            {
                CALayer *bar = [CALayer layer];
                bar.frame = CGRectMake(width * (CGFloat)index + width * 0.15f, frame.size.height - 2.0f, width * 0.7f, 2.0f);
                bar.backgroundColor = color.CGColor;
                bar.cornerRadius = width * 0.35f;
                bar.actions = @{ @"bounds": [NSNull null], @"position": [NSNull null] };
                [container addSublayer:bar];
                [bars addObject:bar];
            }
            [self->_spectrumEntries addObject:@{
                @"layer": container,
                @"bars": bars,
                @"count": @(barCount)
            }];
            layer = container;
        }
        else if ([kind isEqualToString:@"video"])
        {
            id path = [node objectForKeyedSubscript:@"path"];
            if ([path isKindOfClass:[NSString class]] && [[NSFileManager defaultManager] fileExistsAtPath:path])
            {
                AVPlayer *player = [AVPlayer playerWithURL:[NSURL fileURLWithPath:path]];
                AVPlayerLayer *videoLayer = [AVPlayerLayer playerLayerWithPlayer:player];
                videoLayer.frame = frame;
                videoLayer.videoGravity = [[node objectForKeyedSubscript:@"fit"] isEqualToString:@"cover"] ? AVLayerVideoGravityResizeAspectFill : AVLayerVideoGravityResizeAspect;
                NSMutableDictionary *entry = [NSMutableDictionary dictionary];
                [entry setObject:videoLayer forKeyedSubscript:@"layer"];
                [entry setObject:player forKeyedSubscript:@"player"];
                [entry setObject:@YES forKeyedSubscript:@"ready"];
                if ([player currentItem] != nil)
                {
                    __weak OGPluginSceneView *weakSelf = self;
                    id observer = [[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:[player currentItem] queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *notification)
                    {
                        OGPluginSceneView *strongSelf = weakSelf;
                        if (strongSelf != nil && strongSelf->_sceneActive)
                        {
                            [player seekToTime:kCMTimeZero];
                            [player play];
                        }
                    }];
                    [entry setObject:observer forKeyedSubscript:@"observer"];
                }
                [self->_videoEntries addObject:entry];
                layer = videoLayer;
            }
            else
            {
                CALayer *placeholder = [CALayer layer];
                placeholder.frame = frame;
                [self prepareBitmap:node layer:placeholder frame:frame];
                layer = placeholder;
            }
        }
        else if ([kind isEqualToString:@"image"] || [kind isEqualToString:@"mesh"])
        {
            layer = [CALayer layer];
            layer.frame = frame;
            id path = [node objectForKeyedSubscript:@"path"];
            NSString *extension = [path isKindOfClass:[NSString class]] ? [[path pathExtension] lowercaseString] : nil;
            id format = [node objectForKeyedSubscript:@"format"];
            if ([kind isEqualToString:@"image"] && ([@[ @"gif", @"webp", @"apng" ] containsObject:extension] || [@[ @"gif", @"webp", @"apng" ] containsObject:format]))
                animatedImage = YES;
            [node setObject:layer forKeyedSubscript:@"layer"];
            if (animatedImage)
            {
                [self->_animatedEntries addObject:node];
                [self prepareAnimation:node];
            }
            else if ([kind isEqualToString:@"mesh"])
            {
                [self prepareMesh:node layer:layer frame:frame];
            }
            else
            {
                [self prepareBitmap:node layer:layer frame:frame];
            }
        }
        else if ([kind isEqualToString:@"backdrop"])
        {
            layer = [CALayer layer];
            layer.frame = frame;
            UIColor *color = OGSceneColor([node objectForKeyedSubscript:@"color"]);
            if (color == nil)
                color = OGSceneColor([node objectForKeyedSubscript:@"fill"]);
            if (color != nil)
                layer.backgroundColor = color.CGColor;
            [node setObject:layer forKeyedSubscript:@"layer"];
            [self->_backdropEntries addObject:node];
        }
        else
        {
            layer = [CALayer layer];
            layer.frame = frame;
            if ([kind isEqualToString:@"image"])
                [self prepareBitmap:node layer:layer frame:frame];
        }
        if (layer == nil)
            layer = [CALayer layer];
        layer.frame = frame;
        id opacity = [node objectForKeyedSubscript:@"opacity"];
        if ([opacity isKindOfClass:[NSNumber class]])
            layer.opacity = [opacity floatValue];
        if ([[node objectForKeyedSubscript:@"hidden"] boolValue])
            layer.hidden = YES;
        UIColor *backgroundColor = OGSceneColor([node objectForKeyedSubscript:@"backgroundColor"]);
        if (backgroundColor != nil)
            layer.backgroundColor = backgroundColor.CGColor;
        id corner = [node objectForKeyedSubscript:@"corner_radius"];
        if (corner == nil)
            corner = [node objectForKeyedSubscript:@"cornerRadius"];
        if ([corner isKindOfClass:[NSNumber class]])
        {
            layer.cornerRadius = [corner doubleValue];
            layer.masksToBounds = YES;
        }
        id rotation = [node objectForKeyedSubscript:@"rotation"];
        if ([rotation isKindOfClass:[NSNumber class]])
            layer.transform = CATransform3DMakeRotation([rotation doubleValue] * (CGFloat)M_PI / 180.0f, 0.0, 0.0, 1.0);
        id scale = [node objectForKeyedSubscript:@"scale"];
        if ([scale isKindOfClass:[NSNumber class]])
            layer.transform = CATransform3DScale(layer.transform, [scale doubleValue], [scale doubleValue], 1.0);
        layer.actions = @{ @"contents": [NSNull null], @"position": [NSNull null], @"bounds": [NSNull null], @"opacity": [NSNull null], @"transform": [NSNull null] };
        if (![node objectForKeyedSubscript:@"layer"])
            [node setObject:layer forKeyedSubscript:@"layer"];
        [parent addSublayer:layer];
        [self applyAnimations:[node objectForKeyedSubscript:@"animations"] layer:layer origin:frame.origin];
        id physics = [node objectForKeyedSubscript:@"physics"];
        if ([physics isKindOfClass:[NSString class]] && ![physics isEqualToString:@"frame"])
        {
            NSDictionary *entry = @{
                @"layer": layer,
                @"mode": physics,
                @"speed": [node objectForKeyedSubscript:@"speed"] ?: @1.0,
                @"amount": [node objectForKeyedSubscript:@"amount"] ?: @0.2,
                @"radius": [node objectForKeyedSubscript:@"radius"] ?: @20.0,
                @"phase": [node objectForKeyedSubscript:@"phase"] ?: @0.0,
                @"center": [NSValue valueWithCGPoint:layer.position],
                @"baseTransform": [NSValue valueWithCATransform3D:layer.transform],
                @"baseOpacity": @(layer.opacity)
            };
            [self->_dynamicEntries addObject:entry];
        }
        id children = [node objectForKeyedSubscript:@"children"];
        if (![children isKindOfClass:[NSArray class]])
            children = [node objectForKeyedSubscript:@"layers"];
        if ([children isKindOfClass:[NSArray class]])
            [self buildNodes:children parent:layer origin:frame.origin];
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGSize size = OGSceneSize([self->_sceneDescription objectForKeyedSubscript:@"size"]);
    if (size.width >= 1.0 && size.height >= 1.0)
    {
        CGRect bounds = self.bounds;
        CGFloat scaleX = bounds.size.width / size.width;
        CGFloat scaleY = bounds.size.height / size.height;
        self->_sceneRoot.transform = CATransform3DMakeScale(scaleX, scaleY, 1.0);
    }
    else
    {
        self->_sceneRoot.bounds = self.bounds;
        self->_sceneRoot.transform = CATransform3DIdentity;
    }
    [self refreshBackdrops];
}

- (void)didMoveToSuperview
{
    [super didMoveToSuperview];
    [self setNeedsLayout];
}

- (void)refreshBackdrops
{
    for (NSDictionary *entry in self->_backdropEntries)
    {
        CALayer *layer = [entry objectForKeyedSubscript:@"layer"];
        if (![layer isKindOfClass:[CALayer class]])
            continue;
        if (layer.superlayer != nil)
            layer.frame = layer.superlayer.bounds;
    }
}

- (char)isVisibleInWindow
{
    UIWindow *window = self.window;
    if (window == nil)
        return 0;
    if (self.hidden || self.alpha <= 0.01f)
        return 0;
    for (UIView *view = self; view != nil && view != window; view = view.superview)
    {
        if (view.hidden || view.alpha <= 0.01f)
            return 0;
    }
    CGRect rect = [self convertRect:self.bounds toView:window];
    return CGRectIntersectsRect(rect, window.bounds) ? 1 : 0;
}

- (void)updatePlayback:(char)playback
{
    if ((self->_sceneActive != 0) == (playback != 0))
        return;
    self->_sceneActive = playback ? 1 : 0;
    if (playback)
    {
        self->_sceneRoot.speed = 1.0f;
        self->_sceneRoot.timeOffset = 0.0;
        self->_sceneRoot.beginTime = 0.0;
        CFTimeInterval local = [self->_sceneRoot convertTime:CACurrentMediaTime() fromLayer:nil];
        self->_sceneRoot.beginTime = local - self->_pausedAt;
        for (id entry in [self->_animatedEntries copy])
            [self prepareAnimation:entry];
        for (CAEmitterLayer *emitter in self->_emitters)
            emitter.birthRate = 1.0f;
        for (NSDictionary *entry in self->_videoEntries)
        {
            if ([[entry objectForKeyedSubscript:@"ready"] boolValue])
                [(AVPlayer *)[entry objectForKeyedSubscript:@"player"] play];
        }
    }
    else
    {
        self->_pausedAt = [self->_sceneRoot convertTime:CACurrentMediaTime() fromLayer:nil];
        self->_sceneRoot.speed = 0.0f;
        self->_sceneRoot.timeOffset = self->_pausedAt;
        self->_generation++;
        for (NSMutableDictionary *entry in self->_animatedEntries)
        {
            [entry removeObjectForKey:@"frames"];
            [entry setObject:@NO forKeyedSubscript:@"busy"];
            [[entry objectForKeyedSubscript:@"layer"] setContents:nil];
        }
        for (CAEmitterLayer *emitter in self->_emitters)
            emitter.birthRate = 0.0f;
        for (NSDictionary *entry in self->_videoEntries)
            [(AVPlayer *)[entry objectForKeyedSubscript:@"player"] pause];
    }
}

- (void)refreshVisibility
{
    [self updatePlayback:[self isVisibleInWindow]];
}

- (void)advanceFrames:(double)delta
{
    self->_sceneTime += delta;
    [self advanceDynamics];
    [self advanceSpectrum];
    for (NSMutableDictionary *entry in [self->_animatedEntries copy])
    {
        id frames = [entry objectForKeyedSubscript:@"frames"];
        unsigned int count = (unsigned int)[[entry objectForKeyedSubscript:@"count"] unsignedIntegerValue];
        if (frames == nil || count < 2)
            continue;
        if ([[entry objectForKeyedSubscript:@"busy"] boolValue])
            continue;
        double elapsed = [[entry objectForKeyedSubscript:@"elapsed"] doubleValue] + delta;
        double frameDuration = [(TGAnimatedStickerFrames *)frames frameDuration];
        if (frameDuration <= 0.02)
            frameDuration = 0.02;
        if (elapsed >= frameDuration)
        {
            unsigned int index = (unsigned int)[[entry objectForKeyedSubscript:@"index"] unsignedIntegerValue];
            unsigned int steps = (unsigned int)(elapsed / frameDuration);
            if (steps > 4)
                steps = 4;
            [self requestFrame:entry index:(index + steps) % count poster:NO];
            elapsed = fmod(elapsed, frameDuration);
        }
        [entry setObject:@(elapsed) forKeyedSubscript:@"elapsed"];
    }
}

- (void)advanceSpectrum
{
    for (NSDictionary *entry in self->_spectrumEntries)
    {
        CALayer *layer = [entry objectForKeyedSubscript:@"layer"];
        NSArray *bars = [entry objectForKeyedSubscript:@"bars"];
        unsigned int count = (unsigned int)[[entry objectForKeyedSubscript:@"count"] unsignedIntegerValue];
        if (layer == nil || bars == nil || count == 0)
            continue;
        float bands[16];
        memset(bands, 0, sizeof(bands));
        bool hasBands = OGPluginMusicSpectrumCopyBands(bands, 16);
        CGFloat height = layer.bounds.size.height;
        for (NSUInteger index = 0; index < [bars count]; index++)
        {
            CALayer *bar = [bars objectAtIndexedSubscript:index];
            float value = hasBands && index < 16 ? bands[index] : 0.0f;
            if (value < 0.0f)
                value = 0.0f;
            if (value > 1.0f)
                value = 1.0f;
            CGFloat barHeight = MAX(2.0f, height * value);
            CGRect frame = bar.frame;
            frame.origin.y = height - barHeight;
            frame.size.height = barHeight;
            bar.frame = frame;
            bar.opacity = 0.35f + 0.65f * value;
        }
    }
}

- (void)advanceDynamics
{
    for (NSDictionary *entry in self->_dynamicEntries)
    {
        CALayer *layer = [entry objectForKeyedSubscript:@"layer"];
        NSString *mode = [entry objectForKeyedSubscript:@"mode"];
        if (layer == nil || ![mode isKindOfClass:[NSString class]])
            continue;
        double speed = [[entry objectForKeyedSubscript:@"speed"] doubleValue];
        double amount = [[entry objectForKeyedSubscript:@"amount"] doubleValue];
        double radius = [[entry objectForKeyedSubscript:@"radius"] doubleValue];
        double phase = [[entry objectForKeyedSubscript:@"phase"] doubleValue];
        double time = self->_sceneTime * speed + phase;
        CATransform3D base = [[entry objectForKeyedSubscript:@"baseTransform"] CATransform3DValue];
        CGPoint center = [[entry objectForKeyedSubscript:@"center"] CGPointValue];
        if ([mode isEqualToString:@"spin"] || [mode isEqualToString:@"turn"] || [mode isEqualToString:@"twist"])
        {
            layer.transform = CATransform3DRotate(base, (CGFloat)time, 0.0, 0.0, 1.0);
        }
        else if ([mode isEqualToString:@"orbit"] || [mode isEqualToString:@"swirl"] || [mode isEqualToString:@"chaos"])
        {
            layer.position = CGPointMake(center.x + (CGFloat)(radius * cos(time)), center.y + (CGFloat)(radius * sin(time)));
        }
        else if ([mode isEqualToString:@"pulse"] || [mode isEqualToString:@"twinkle"])
        {
            CGFloat factor = 1.0f + (CGFloat)(amount * sin(time));
            layer.transform = CATransform3DScale(base, factor, factor, 1.0);
        }
        else if ([mode isEqualToString:@"flow"] || [mode isEqualToString:@"scatter"])
        {
            layer.position = CGPointMake(center.x + (CGFloat)(radius * sin(time)), center.y + (CGFloat)(amount * cos(time * 0.5)));
        }
    }
}

- (void)prepareCaptureAtTime:(double)time
{
    if (self->_sceneActive == 0)
        [self updatePlayback:YES];
    double target = time > 0.0 ? time : 0.0;
    double delta = target - self->_sceneTime;
    if (delta < 0.0)
        delta = 0.0;
    [self advanceFrames:delta];
    id nodes = [self->_sceneDescription objectForKeyedSubscript:@"layers"];
    [self applyCaptureTimeline:nodes layers:[self->_sceneRoot sublayers] time:target];
    self->_sceneRoot.speed = 0.0f;
    self->_sceneRoot.timeOffset = target;
}

- (void)applyCaptureTimeline:(id)nodes layers:(id)layers time:(double)time
{
    if (![nodes isKindOfClass:[NSArray class]] || ![layers isKindOfClass:[NSArray class]])
        return;
    NSUInteger count = MIN([nodes count], [layers count]);
    for (NSUInteger index = 0; index < count; index++)
    {
        NSDictionary *node = [nodes objectAtIndexedSubscript:index];
        CALayer *layer = [layers objectAtIndexedSubscript:index];
        if (![node isKindOfClass:[NSDictionary class]] || ![layer isKindOfClass:[CALayer class]])
            continue;
        OGSceneApplyAnimationsAtTime(layer, [node objectForKeyedSubscript:@"animations"], time);
        id children = [node objectForKeyedSubscript:@"children"];
        if (![children isKindOfClass:[NSArray class]])
            children = [node objectForKeyedSubscript:@"layers"];
        if ([children isKindOfClass:[NSArray class]])
            [self applyCaptureTimeline:children layers:[layer sublayers] time:time];
    }
}

- (char)captureReady
{
    if (self->_pendingCaptureImages != 0 || self->_captureFailed != 0)
        return 0;
    for (NSDictionary *entry in self->_animatedEntries)
    {
        if ([[entry objectForKeyedSubscript:@"busy"] boolValue])
            return 0;
        CALayer *layer = [entry objectForKeyedSubscript:@"layer"];
        if (layer.contents == nil)
            return 0;
    }
    return 1;
}

- (void)didMoveToWindow
{
    [super didMoveToWindow];
    BOOL play = self.window != nil && self->_needsPlayback != 0;
    if (play)
        [[OGPluginSceneTicker shared] addScene:self];
    else
        [[OGPluginSceneTicker shared] removeScene:self];
    if (self.window == nil)
        [self updatePlayback:NO];
}

- (void)stop
{
    self->_generation++;
    [self updatePlayback:NO];
    [[OGPluginSceneTicker shared] removeScene:self];
    for (NSDictionary *entry in [self->_videoEntries copy])
    {
        id observer = [entry objectForKeyedSubscript:@"observer"];
        if (observer != nil)
            [[NSNotificationCenter defaultCenter] removeObserver:observer];
    }
    [self->_animatedEntries removeAllObjects];
    [self->_dynamicEntries removeAllObjects];
    [self removeFromSuperview];
}

- (void)dealloc
{
    for (NSDictionary *entry in self->_videoEntries)
    {
        id observer = [entry objectForKeyedSubscript:@"observer"];
        if (observer != nil)
            [[NSNotificationCenter defaultCenter] removeObserver:observer];
    }
}

@end

#endif
