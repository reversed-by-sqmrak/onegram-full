#import "OGPlugins.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

@class OGPluginSceneView;
@class OGPluginProfileState;

FOUNDATION_EXPORT char OGProfileStateAssociationKey;
FOUNDATION_EXPORT void OGPluginUIProfileEditEvent(UIViewController *controller, NSDictionary *event);
FOUNDATION_EXPORT void OGPluginUIProfileAction(UIViewController *controller, NSString *target, NSString *gesture, bool primary);

@protocol OGPluginSceneViewAccess <NSObject>

- (void)prepareCaptureAtTime:(double)time;
- (BOOL)captureReady;
- (void)stop;

@end

@protocol OGProfileStateAccess <NSObject>

- (BOOL)editing;
- (NSDictionary *)style;
- (UIView *)cardContainer;
- (NSArray *)hitBlocks;
- (CAShapeLayer *)editHighlight;
- (NSArray *)installedRows;
- (UIView *)headerEditSurface;
- (NSDictionary *)headerParts;
- (UIView *)banner;

@end

static inline id<OGProfileStateAccess> OGProfileStateForController(UIViewController *controller)
{
    if (controller == nil)
        return nil;
    return (id<OGProfileStateAccess>)objc_getAssociatedObject(controller, &OGProfileStateAssociationKey);
}

static inline void OGProfileSetStateForController(UIViewController *controller, id<OGProfileStateAccess> state)
{
    if (controller != nil)
        objc_setAssociatedObject(controller, &OGProfileStateAssociationKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static inline OGPluginSceneView *OGProfileSceneViewWithDescription(NSDictionary *description)
{
    Class sceneClass = NSClassFromString(@"OGPluginSceneView");
    if (sceneClass == Nil)
        return nil;
    return ((id (*)(id, SEL, id))objc_msgSend)(sceneClass, @selector(viewWithDescription:), description);
}

#endif
