#import "OGPluginUI.h"

#if OG_PLUGINS_AVAILABLE

#import "OGPythonBridge.h"
#import "OGPythonRuntime.h"
#import "OGPluginUIPrivate.h"
#import "OGPluginUIWeakReference.h"
#import "OGPluginSDKDecoration.h"
#import "OGPluginUIFrameInvalidator.h"
#import "OGPluginUIFloatingView.h"
#import "OGPluginUIPresentedScene.h"
#import "OGPluginUIChatListSurfaceHost.h"
#import "OGProfileSupport.h"
#import "OGSDKInputHolder.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGHacks.h"

#include <pthread.h>
#include <math.h>
#include <objc/runtime.h>
#import <QuartzCore/QuartzCore.h>

extern void OGPluginMusicSpectrumSetActive(bool active);

NSString *const OGPluginUIServiceMessageDidChangeNotification = @"OGPluginUIServiceMessageDidChangeNotification";
NSString *const OGPluginUIPayloadCellKey = @"cell";
NSString *const OGPluginUIPayloadMessageKey = @"message";
NSString *const OGPluginUIPayloadMessageIdKey = @"messageId";
NSString *const OGPluginUIPayloadIndexKey = @"index";
NSString *const OGPluginUIPayloadCollapseKey = @"collapse";
NSString *const OGPluginUIPayloadFrameKey = @"frame";
NSString *const OGPluginUIPayloadHeightKey = @"height";
NSString *const OGPluginUIPayloadContentFrameKey = @"contentFrame";
NSString *const OGPluginUIPayloadFirstInChatKey = @"firstInChat";
NSString *const OGPluginUIPayloadLastInChatListKey = @"lastInChatList";

static volatile uint32_t OGPluginUIInterestMask = 0;
static NSMutableDictionary *OGPluginUIHeights = nil;
static volatile int32_t OGPluginUIHeightCount = 0;
static pthread_mutex_t OGPluginUIHeightsLock = PTHREAD_MUTEX_INITIALIZER;

char OGPluginUIMessageGenerationKey = 0;
char OGPluginUIConversationGenerationKey = 0;
char OGPluginUIChatHeaderGenerationKey = 0;
static char OGPluginUIChatHeaderAvatarKey = 0;
char OGPluginUIDialogGenerationKey = 0;
char OGPluginUIProfileGenerationKey = 0;
char OGPluginUITrackedConversationKey = 0;
char OGPluginUIInputTextKey = 0;
char OGPluginUIInputLayoutKey = 0;

static NSArray *OGPluginUIChatListSurfaces = nil;
static char OGPluginUIChatListSurfaceHostKey = 0;
static NSHashTable *OGPluginUIChatListSurfaceOwners = nil;
static NSHashTable *OGPluginUIChatHeaderControllers = nil;
static NSMutableArray *OGPluginUIPendingEvents = nil;
static NSMutableArray *OGPluginUISynchronousEvents = nil;
static bool OGPluginUIEventScheduled = false;
static pthread_mutex_t OGPluginUIEventLock = PTHREAD_MUTEX_INITIALIZER;
static uint32_t OGPluginUISynchronousMask = 0;
static uint32_t OGPluginUISynchronousCounters[6] = {0, 0, 0, 0, 0, 0};
static NSMutableDictionary *OGPluginUIBindStates = nil;
static uint64_t OGPluginUIGenerationCounter = 0;

static NSString *OGPluginUIPhaseName(OGPluginUIConversationPhase phase)
{
    switch (phase)
    {
        case OGPluginUIConversationPhaseCreate:
            return @"create";
        case OGPluginUIConversationPhaseResume:
            return @"resume";
        case OGPluginUIConversationPhaseVisible:
            return @"visible";
        case OGPluginUIConversationPhasePause:
            return @"pause";
        case OGPluginUIConversationPhaseHidden:
            return @"hidden";
        case OGPluginUIConversationPhaseDestroy:
            return @"destroy";
    }
    return nil;
}

static NSString *OGPluginUIHeightKey(int64_t peerId, int32_t messageId)
{
    return [[NSString alloc] initWithFormat:@"%lld:%d", (long long)peerId, (int)messageId];
}

static bool OGPluginUISetHeight(int64_t peerId, int32_t messageId, CGFloat height)
{
    NSString *key = OGPluginUIHeightKey(peerId, messageId);
    bool changed = false;
    pthread_mutex_lock(&OGPluginUIHeightsLock);
    if (OGPluginUIHeights == nil)
        OGPluginUIHeights = [[NSMutableDictionary alloc] init];
    NSNumber *previous = OGPluginUIHeights[key];
    if (height < 0.0f)
    {
        if (previous != nil)
        {
            [OGPluginUIHeights removeObjectForKey:key];
            changed = true;
        }
    }
    else if (previous == nil || ABS([previous doubleValue] - height) > 0.5)
    {
        OGPluginUIHeights[key] = @(height);
        changed = true;
    }
    OGPluginUIHeightCount = (int32_t)OGPluginUIHeights.count;
    pthread_mutex_unlock(&OGPluginUIHeightsLock);
    __sync_synchronize();
    return changed;
}

static void OGPluginUIClearHeights(int64_t peerId)
{
    NSString *prefix = [[NSString alloc] initWithFormat:@"%lld:", (long long)peerId];
    pthread_mutex_lock(&OGPluginUIHeightsLock);
    NSMutableArray *keys = [[NSMutableArray alloc] init];
    for (NSString *key in OGPluginUIHeights)
    {
        if ([key hasPrefix:prefix])
            [keys addObject:key];
    }
    [OGPluginUIHeights removeObjectsForKeys:keys];
    OGPluginUIHeightCount = (int32_t)OGPluginUIHeights.count;
    pthread_mutex_unlock(&OGPluginUIHeightsLock);
    __sync_synchronize();
}

bool OGPluginUIMessageHeight(int64_t peerId, int32_t messageId, CGFloat *height)
{
    __sync_synchronize();
    if (OGPluginUIHeightCount == 0)
        return false;
    NSString *key = OGPluginUIHeightKey(peerId, messageId);
    pthread_mutex_lock(&OGPluginUIHeightsLock);
    NSNumber *value = OGPluginUIHeights[key];
    pthread_mutex_unlock(&OGPluginUIHeightsLock);
    if (value == nil)
        return false;
    if (height != NULL)
        *height = (CGFloat)[value doubleValue];
    return true;
}

bool OGPluginUIWants(OGPluginUIInterest interest)
{
    __sync_synchronize();
    return (OGPluginUIInterestMask & interest) != 0 && OGPythonRuntimeIsRunning();
}

bool OGPluginUIConversationsEnabled(void)
{
    return OGPythonRuntimeIsRunning();
}

static CGFloat OGPluginUIStateNumber(NSDictionary *state, NSString *key, CGFloat fallback)
{
    id value = state[key];
    return [value isKindOfClass:[NSNumber class]] ? (CGFloat)[value doubleValue] : fallback;
}

static OGPluginUIMessageCellState OGPluginUIParseState(NSDictionary *state)
{
    OGPluginUIMessageCellState result;
    result.alpha = MAX(0.0f, MIN(1.0f, OGPluginUIStateNumber(state, @"alpha", 1.0f)));
    result.hidden = [state[@"hidden"] isKindOfClass:[NSNumber class]] && [state[@"hidden"] boolValue];
    result.translationX = OGPluginUIStateNumber(state, @"translationX", 0.0f);
    result.translationY = OGPluginUIStateNumber(state, @"translationY", 0.0f);
    result.scaleX = OGPluginUIStateNumber(state, @"scaleX", 1.0f);
    result.scaleY = OGPluginUIStateNumber(state, @"scaleY", 1.0f);
    result.height = OGPluginUIStateNumber(state, @"height", -1.0f);
    return result;
}

static void OGPluginUIApplyMessageState(UIViewController<OGPluginUIConversationHost> *controller, UIView *cell, int64_t peerId, int32_t messageId, NSDictionary *state)
{
    if (controller == nil || cell == nil || ![state isKindOfClass:[NSDictionary class]])
        return;
    OGPluginUIMessageCellState parsed = OGPluginUIParseState(state);
    [controller pluginUIApplyMessageCellState:parsed toCell:cell];
    [OGPluginSDKDecoration baseMessageStateDidChange:cell controller:controller];
    if (messageId != 0 && OGPluginUISetHeight(peerId, messageId, parsed.height))
        [[OGPluginUIFrameInvalidator shared] invalidateController:controller];
}

static void OGPluginUIQueueRemoveEventsForCell(id cell)
{
    if (cell == nil)
        return;
    pthread_mutex_lock(&OGPluginUIEventLock);
    for (NSInteger index = (NSInteger)OGPluginUISynchronousEvents.count - 1; index >= 0; index--)
    {
        NSDictionary *event = OGPluginUISynchronousEvents[(NSUInteger)index];
        OGPluginUIWeakReference *reference = event[@"cellReference"];
        if (reference != nil && reference.value == cell)
            [OGPluginUISynchronousEvents removeObjectAtIndex:(NSUInteger)index];
    }
    pthread_mutex_unlock(&OGPluginUIEventLock);
}

static void OGPluginUIQueueRemoveEventsForController(id controller)
{
    if (controller == nil)
        return;
    pthread_mutex_lock(&OGPluginUIEventLock);
    for (NSInteger index = (NSInteger)OGPluginUISynchronousEvents.count - 1; index >= 0; index--)
    {
        NSDictionary *event = OGPluginUISynchronousEvents[(NSUInteger)index];
        OGPluginUIWeakReference *reference = event[@"controllerReference"];
        if (reference != nil && reference.value == controller)
            [OGPluginUISynchronousEvents removeObjectAtIndex:(NSUInteger)index];
    }
    pthread_mutex_unlock(&OGPluginUIEventLock);
}

static bool OGPluginUIRemovedFromNavigation(UIViewController *controller)
{
    UINavigationController *navigationController = controller.navigationController;
    if (navigationController == nil)
        return true;
    UIViewController *candidate = controller;
    while (candidate != nil)
    {
        if (candidate.parentViewController == navigationController)
            break;
        candidate = candidate.parentViewController;
    }
    if (candidate == nil)
        return true;
    return ![navigationController.viewControllers containsObject:candidate];
}

static void OGPluginUIApplyHeaderSubtitleInternal(UIViewController *controller, NSString *subtitle)
{
    if (subtitle != nil)
    {
        if (OGPluginUIChatHeaderControllers == nil)
            OGPluginUIChatHeaderControllers = TGWeakObjectHashTable();
        [OGPluginUIChatHeaderControllers addObject:controller];
    }
    else if (OGPluginUIChatHeaderControllers != nil)
    {
        [OGPluginUIChatHeaderControllers removeObject:controller];
    }
    [(UIViewController<OGPluginUIChatHeaderHost> *)controller pluginUIApplyHeaderSubtitle:subtitle];
}

static NSArray *OGPluginUIViewport(UIViewController *controller)
{
    CGSize size = controller.view != nil ? controller.view.bounds.size : CGSizeZero;
    return @[@(size.width), @(size.height)];
}

void OGPluginUIConversationEvent(UIViewController<OGPluginUIConversationHost> *controller, OGPluginUIConversationPhase phase, bool backward)
{
    NSString *name = OGPluginUIPhaseName(phase);
    if (controller == nil || name == nil)
        return;
    __sync_synchronize();
    uint32_t mask = OGPluginUIInterestMask;
    bool running = OGPythonRuntimeIsRunning() == 1;
    bool tracked = objc_getAssociatedObject(controller, &OGPluginUITrackedConversationKey) != nil;
    NSMutableDictionary *payload = nil;
    if (((mask & 8) != 0 && running) || tracked)
    {
        payload = [NSMutableDictionary dictionaryWithDictionary:@{
            @"controller": controller,
            @"phase": name,
            @"backward": @(backward),
            @"preview": @([controller pluginUIPreviewMode]),
            @"peerId": @([controller pluginUIPeerId])
        }];
        if (phase <= OGPluginUIConversationPhaseVisible)
        {
            CGRect inputFrame = [controller pluginUIInputFrame];
            payload[@"viewport"] = OGPluginUIViewport(controller);
            payload[@"scale"] = @([UIScreen mainScreen].scale);
            payload[@"inputFrame"] = @[@(inputFrame.origin.x), @(inputFrame.origin.y), @(inputFrame.size.width), @(inputFrame.size.height)];
            NSArray *messages = [controller pluginUIMessages];
            payload[@"messages"] = messages != nil ? messages : @[];
        }
    }
    if ((mask & 0x40) != 0 && running)
    {
        NSDictionary *sdkPayload = @{@"controller": controller, @"phase": name, @"peerId": @([controller pluginUIPeerId])};
        OGPluginUIEmitEvent(@"sdk_conversation", sdkPayload, nil, nil);
    }
    if ((mask & 0x400) != 0 && running)
    {
        NSDictionary *floatingPayload = @{@"controller": controller, @"phase": name, @"peerId": @([controller pluginUIPeerId])};
        OGPluginUIEmitEvent(@"sdk_floating_conversation", floatingPayload, nil, nil);
    }
    if (payload != nil)
        OGPluginUIEmitEvent(@"conversation", payload, nil, nil);
    if (phase == OGPluginUIConversationPhaseDestroy)
    {
        OGPluginUIGenerationCounter++;
        NSNumber *generation = @(OGPluginUIGenerationCounter);
        objc_setAssociatedObject(controller, &OGPluginUIConversationGenerationKey, generation, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        OGPluginUIQueueRemoveEventsForController(controller);
        objc_setAssociatedObject(controller, &OGPluginUITrackedConversationKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        OGPluginUIClearHeights([controller pluginUIPeerId]);
    }
}

void OGPluginUIProfileEvent(UIViewController *controller, OGPluginUIConversationPhase phase)
{
    NSString *name = OGPluginUIPhaseName(phase);
    if (controller == nil || name == nil || ![controller conformsToProtocol:@protocol(OGPluginUIProfileHost)])
        return;
    bool removed = (phase == OGPluginUIConversationPhasePause || phase == OGPluginUIConversationPhaseHidden) && OGPluginUIRemovedFromNavigation(controller);
    int64_t peerId = [(UIViewController<OGPluginUIProfileHost> *)controller pluginUIProfilePeerId];
    __sync_synchronize();
    uint32_t mask = OGPluginUIInterestMask;
    bool running = OGPythonRuntimeIsRunning() == 1;
    if ((mask & OGPluginUIInterestProfile) != 0 && running)
    {
        NSDictionary *payload = @{
            @"controller": controller,
            @"phase": name,
            @"backward": @(removed),
            @"peer": @(peerId),
            @"viewport": OGPluginUIViewport(controller),
            @"scale": @([UIScreen mainScreen].scale)
        };
        OGPluginUIEmitEvent(@"profile", payload, nil, nil);
        if (phase == OGPluginUIConversationPhaseHidden && removed)
        {
            NSDictionary *destroy = @{@"controller": controller, @"phase": @"destroy", @"backward": @true, @"peer": @(peerId)};
            OGPluginUIEmitEvent(@"profile", destroy, nil, nil);
        }
    }
    if ((mask & 0x80) != 0 && running)
    {
        if (phase == OGPluginUIConversationPhaseHidden || phase == OGPluginUIConversationPhaseDestroy)
        {
            objc_setAssociatedObject(controller, &OGPluginUIProfileGenerationKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [OGPluginSDKDecoration resetProfile:controller];
            NSDictionary *payload = @{@"controller": controller, @"phase": @"destroy", @"peer": @(peerId)};
            OGPluginUIEmitEvent(@"sdk_profile", payload, nil, nil);
        }
        else if (phase == OGPluginUIConversationPhaseResume || phase == OGPluginUIConversationPhaseVisible)
        {
            OGPluginUIGenerationCounter++;
            NSNumber *generation = @(OGPluginUIGenerationCounter);
            objc_setAssociatedObject(controller, &OGPluginUIProfileGenerationKey, generation, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSDictionary *payload = @{@"controller": controller, @"phase": name, @"peer": @(peerId), @"sdkGeneration": generation};
            OGPluginUIEmitEvent(@"sdk_profile", payload, nil, nil);
        }
    }
}

void OGPluginUISettingsEvent(UIViewController *controller, OGPluginUIConversationPhase phase)
{
    NSString *name = OGPluginUIPhaseName(phase);
    if (controller == nil || name == nil || ![controller conformsToProtocol:@protocol(OGPluginUISettingsHost)])
        return;
    __sync_synchronize();
    uint32_t mask = OGPluginUIInterestMask;
    if ((mask & OGPluginUIInterestSettings) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    bool removed = (phase == OGPluginUIConversationPhasePause || phase == OGPluginUIConversationPhaseHidden) && OGPluginUIRemovedFromNavigation(controller);
    NSDictionary *payload = @{
        @"controller": controller,
        @"phase": name,
        @"backward": @(removed),
        @"viewport": OGPluginUIViewport(controller),
        @"scale": @([UIScreen mainScreen].scale),
        @"hasMainTabs": @(controller.tabBarController != nil)
    };
    OGPluginUIEmitEvent(@"settings", payload, nil, nil);
    if (phase == OGPluginUIConversationPhaseHidden && removed)
    {
        NSDictionary *destroy = @{@"controller": controller, @"phase": @"destroy", @"backward": @true};
        OGPluginUIEmitEvent(@"settings", destroy, nil, nil);
    }
}

void OGPluginUIMessageCellBind(UIViewController<OGPluginUIConversationHost> *controller, NSDictionary *payload)
{
    UIView *cell = payload[OGPluginUIPayloadCellKey];
    id message = payload[OGPluginUIPayloadMessageKey];
    int32_t messageId = (int32_t)[payload[OGPluginUIPayloadMessageIdKey] intValue];
    __sync_synchronize();
    if (controller == nil || cell == nil || message == nil || messageId == 0 || (OGPluginUIInterestMask & 1) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    OGPluginUIQueueRemoveEventsForCell(cell);
    OGPluginUIGenerationCounter++;
    NSNumber *generation = @(OGPluginUIGenerationCounter);
    objc_setAssociatedObject(cell, &OGPluginUIMessageGenerationKey, generation, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [OGPluginSDKDecoration resetMessage:cell controller:controller];
    id conversationGeneration = objc_getAssociatedObject(controller, &OGPluginUIConversationGenerationKey);
    int64_t peerId = [controller pluginUIPeerId];
    OGPluginUIMessageCellState identity = {1.0f, false, 0.0f, 0.0f, 1.0f, 1.0f, -1.0f};
    [controller pluginUIApplyMessageCellState:identity toCell:cell];
    NSString *stateKey = [NSString stringWithFormat:@"%lld:%d", (long long)peerId, (int)messageId];
    NSDictionary *stored = OGPluginUIBindStates != nil ? OGPluginUIBindStates[stateKey] : nil;
    if (stored != nil)
        OGPluginUIApplyMessageState(controller, cell, peerId, messageId, stored);
    NSMutableDictionary *event = [[NSMutableDictionary alloc] initWithDictionary:payload];
    event[@"event"] = @"bind";
    event[@"controller"] = controller;
    event[@"bindingToken"] = generation;
    event[@"sdkGeneration"] = generation;
    event[@"peerId"] = @(peerId);
    __weak UIView *weakCell = cell;
    __weak UIViewController *weakController = controller;
    void (^completion)(id) = ^(id result)
    {
        UIView *strongCell = weakCell;
        UIViewController *strongController = weakController;
        if (strongCell == nil || strongController == nil)
            return;
        if (objc_getAssociatedObject(strongCell, &OGPluginUIMessageGenerationKey) != generation)
            return;
        if (objc_getAssociatedObject(strongController, &OGPluginUIConversationGenerationKey) != conversationGeneration)
            return;
        if ([(UIViewController<OGPluginUIConversationHost> *)strongController pluginUIMessageIdForCell:strongCell] != messageId)
            return;
        if ([(UIViewController<OGPluginUIConversationHost> *)strongController pluginUIPeerId] != peerId)
            return;
        if (![result isKindOfClass:[NSDictionary class]])
            return;
        if (OGPluginUIBindStates == nil)
            OGPluginUIBindStates = [[NSMutableDictionary alloc] init];
        if (OGPluginUIBindStates.count >= 0x800 && OGPluginUIBindStates[stateKey] == nil)
            [OGPluginUIBindStates removeAllObjects];
        OGPluginUIBindStates[stateKey] = result;
        OGPluginUIApplyMessageState((UIViewController<OGPluginUIConversationHost> *)strongController, strongCell, peerId, messageId, result);
    };
    OGPluginUIEmitEvent(@"message_cell", event, @YES, [completion copy]);
}

void OGPluginUIMessageCellUnbind(UIViewController<OGPluginUIConversationHost> *controller, UIView *cell)
{
    if (controller == nil || cell == nil)
        return;
    objc_setAssociatedObject(cell, &OGPluginUIMessageGenerationKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [OGPluginSDKDecoration resetMessage:cell controller:controller];
    OGPluginUIQueueRemoveEventsForCell(cell);
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 1) != 0 && OGPythonRuntimeIsRunning() == 1)
    {
        NSDictionary *event = @{@"event": @"unbind", @"controller": controller, @"cell": cell};
        OGPluginUIEmitEvent(@"message_cell", event, nil, nil);
    }
    OGPluginUIMessageCellState identity = {1.0f, false, 0.0f, 0.0f, 1.0f, 1.0f, -1.0f};
    [controller pluginUIApplyMessageCellState:identity toCell:cell];
}

void OGPluginUIDialogCellBind(UIView *cell, UIViewController *controller, NSDictionary *dialog)
{
    if (cell == nil)
        return;
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x100) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    OGPluginUIQueueRemoveEventsForCell(cell);
    [OGPluginSDKDecoration resetDialog:cell];
    OGPluginUIGenerationCounter++;
    NSNumber *generation = @(OGPluginUIGenerationCounter);
    objc_setAssociatedObject(cell, &OGPluginUIDialogGenerationKey, generation, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSMutableDictionary *event = [@{
        @"event": @"bind",
        @"cell": cell,
        @"dialog": dialog != nil ? dialog : @{},
        @"sdkGeneration": generation
    } mutableCopy];
    if (controller != nil)
        event[@"controller"] = controller;
    OGPluginUIEmitEvent(@"sdk_dialog", event, @YES, nil);
}

void OGPluginUIDialogCellUnbind(UIView *cell)
{
    if (cell == nil)
        return;
    objc_setAssociatedObject(cell, &OGPluginUIDialogGenerationKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    OGPluginUIQueueRemoveEventsForCell(cell);
    [OGPluginSDKDecoration resetDialog:cell];
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x100) != 0 && OGPythonRuntimeIsRunning() == 1)
    {
        NSDictionary *event = @{@"event": @"unbind", @"cell": cell};
        OGPluginUIEmitEvent(@"sdk_dialog", event, nil, nil);
    }
}

static UIViewController<OGPluginUIConversationHost> *OGPluginUIHost(UIViewController *controller)
{
    return [controller conformsToProtocol:@protocol(OGPluginUIConversationHost)] ? (UIViewController<OGPluginUIConversationHost> *)controller : nil;
}

static UIViewController *OGPluginUITopController(void)
{
    UIWindow *window = [UIApplication sharedApplication].keyWindow;
    UIViewController *controller = [window respondsToSelector:@selector(rootViewController)] ? window.rootViewController : nil;
    if (controller == nil)
    {
        for (UIView *view in window.subviews)
        {
            UIResponder *responder = view.nextResponder;
            if ([responder isKindOfClass:[UIViewController class]])
                controller = (UIViewController *)responder;
        }
    }
    while (controller != nil)
    {
        UIViewController *presented = [controller respondsToSelector:@selector(presentedViewController)] ? controller.presentedViewController : controller.modalViewController;
        if (presented != nil)
            controller = presented;
        else if ([controller isKindOfClass:[UINavigationController class]])
            controller = [(UINavigationController *)controller topViewController];
        else if ([controller isKindOfClass:[UITabBarController class]])
            controller = [(UITabBarController *)controller selectedViewController];
        else
            return controller;
    }
    return nil;
}


static UIView *OGPluginUIFindView(UIView *view, NSString *identifier)
{
    if (view == nil)
        return nil;
    if ([[view accessibilityIdentifier] isEqualToString:identifier])
        return view;
    for (UIView *subview in view.subviews)
    {
        UIView *match = OGPluginUIFindView(subview, identifier);
        if (match != nil)
            return match;
    }
    return nil;
}

static void OGPluginUIBindVisibleMessageCells(void)
{
    UIViewController *top = OGPluginUITopController();
    UIViewController<OGPluginUIConversationHost> *host = OGPluginUIHost(top);
    if (host == nil)
        return;
    for (NSDictionary *payload in [host pluginUIVisibleMessageCells])
        OGPluginUIMessageCellBind(host, payload);
}

static void OGPluginUIUnbindVisibleMessageCells(void)
{
    UIViewController *top = OGPluginUITopController();
    UIViewController<OGPluginUIConversationHost> *host = OGPluginUIHost(top);
    if (host != nil)
    {
        for (NSDictionary *payload in [host pluginUIVisibleMessageCells])
            OGPluginUIMessageCellUnbind(host, payload[OGPluginUIPayloadCellKey]);
    }
    [OGPluginUIBindStates removeAllObjects];
    if (host != nil)
    {
        OGPluginUIClearHeights([host pluginUIPeerId]);
        [host pluginUIInvalidateItemLayout];
    }
}

void OGPluginUIDialogsEvent(UIViewController *controller, OGPluginUIConversationPhase phase)
{
    NSString *name = OGPluginUIPhaseName(phase);
    if (controller == nil || name == nil || ![controller conformsToProtocol:@protocol(OGPluginUIDialogsHost)])
        return;
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x40000) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    bool backward = false;
    if (phase == OGPluginUIConversationPhasePause || phase == OGPluginUIConversationPhaseHidden)
        backward = OGPluginUIRemovedFromNavigation(controller);
    NSDictionary *payload = @{
        @"controller": controller,
        @"phase": name,
        @"backward": @(backward),
        @"viewport": OGPluginUIViewport(controller),
        @"scale": @([UIScreen mainScreen].scale),
        @"hasMainTabs": @(controller.tabBarController != nil),
        @"onlySelect": @([(UIViewController<OGPluginUIDialogsHost> *)controller pluginUIDialogsOnlySelect])
    };
    OGPluginUIEmitEvent(@"dialogs", payload, nil, nil);
    if (phase == OGPluginUIConversationPhaseHidden && backward)
    {
        NSDictionary *destroy = @{@"controller": controller, @"phase": @"destroy", @"backward": @1};
        OGPluginUIEmitEvent(@"dialogs", destroy, nil, nil);
    }
}

void OGPluginUIChatHeaderUpdated(UIViewController *controller)
{
    if (controller == nil || ![controller isViewLoaded])
        return;
    __sync_synchronize();
    uint32_t mask = OGPluginUIInterestMask;
    if ((mask & 0x80000) != 0 && OGPythonRuntimeIsRunning() != 0)
    {
        OGPluginUIGenerationCounter++;
        NSNumber *generation = @(OGPluginUIGenerationCounter);
        objc_setAssociatedObject(controller, &OGPluginUIChatHeaderGenerationKey, generation, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSString *status = [(UIViewController<OGPluginUIChatHeaderHost> *)controller pluginUIHeaderStatus];
        NSString *typing = [(UIViewController<OGPluginUIChatHeaderHost> *)controller pluginUIHeaderTypingStatus];
        NSDictionary *payload = @{
            @"controller": controller,
            @"event": @"subtitle",
            @"peerId": @([(UIViewController<OGPluginUIChatHeaderHost> *)controller pluginUIPeerId]),
            @"status": status != nil ? status : @"",
            @"typing": typing != nil ? typing : @""
        };
        __weak UIViewController *weakController = controller;
        void (^completion)(id) = ^(id result)
        {
            UIViewController *strongController = weakController;
            if (strongController == nil)
                return;
            if (objc_getAssociatedObject(strongController, &OGPluginUIChatHeaderGenerationKey) != generation)
                return;
            NSString *subtitle = nil;
            if ([result isKindOfClass:[NSDictionary class]])
            {
                id value = result[@"subtitle"];
                if ([value isKindOfClass:[NSString class]])
                    subtitle = value;
            }
            OGPluginUIApplyHeaderSubtitleInternal(strongController, subtitle);
        };
        OGPluginUIEmitEvent(@"chat_header", payload, nil, [completion copy]);
    }
    else
    {
        id generation = objc_getAssociatedObject(controller, &OGPluginUIChatHeaderGenerationKey);
        if (generation != nil)
            objc_setAssociatedObject(controller, &OGPluginUIChatHeaderGenerationKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (OGPluginUIChatHeaderControllers != nil && [OGPluginUIChatHeaderControllers containsObject:controller])
        {
            [OGPluginUIChatHeaderControllers removeObject:controller];
            [(UIViewController<OGPluginUIChatHeaderHost> *)controller pluginUIApplyHeaderSubtitle:nil];
        }
    }
}

bool OGPluginUIChatHeaderAvatarPressed(UIViewController *controller, SEL selector)
{
    (void)selector;
    if (controller == nil)
        return false;
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x80000) == 0 || OGPythonRuntimeIsRunning() != 1)
        return false;
    if (objc_getAssociatedObject(controller, &OGPluginUIChatHeaderAvatarKey) != nil)
        return true;
    objc_setAssociatedObject(controller, &OGPluginUIChatHeaderAvatarKey, @1, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIViewController<OGPluginUIChatHeaderHost> *host = (UIViewController<OGPluginUIChatHeaderHost> *)controller;
    NSDictionary *payload = @{
        @"controller": controller,
        @"event": @"avatar",
        @"peerId": @([host pluginUIPeerId])
    };
    __weak UIViewController *weakController = controller;
    void (^completion)(id) = ^(id result)
    {
        UIViewController *strongController = weakController;
        if (strongController == nil)
            return;
        objc_setAssociatedObject(strongController, &OGPluginUIChatHeaderAvatarKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (![strongController isViewLoaded])
            return;
        UIWindow *window = strongController.view.window;
        if (window == nil)
            return;
        id cancelled = nil;
        if ([result isKindOfClass:[NSDictionary class]])
            cancelled = result[@"cancelled"];
        if (![cancelled isKindOfClass:[NSNumber class]] || ![cancelled boolValue])
            [(UIViewController<OGPluginUIChatHeaderHost> *)strongController pluginUIOpenProfile];
    };
    OGPluginUIEmitEvent(@"chat_header", payload, nil, [completion copy]);
    return true;
}

static void OGPluginUIDrainEvents(void)
{
    for (int processed = 0; processed < 8; processed++)
    {
        NSMutableDictionary *event = nil;
        pthread_mutex_lock(&OGPluginUIEventLock);
        if (OGPluginUIPendingEvents.count != 0)
        {
            event = OGPluginUIPendingEvents[0];
            [OGPluginUIPendingEvents removeObjectAtIndex:0];
        }
        else if (OGPluginUISynchronousEvents.count != 0)
        {
            event = [OGPluginUISynchronousEvents lastObject];
            [OGPluginUISynchronousEvents removeLastObject];
        }
        else
        {
            OGPluginUIEventScheduled = false;
            pthread_mutex_unlock(&OGPluginUIEventLock);
            return;
        }
        pthread_mutex_unlock(&OGPluginUIEventLock);
        if (event == nil)
            continue;
        NSMutableDictionary *payload = event[@"payload"];
        OGPluginUIWeakReference *controllerReference = event[@"controllerReference"];
        if (controllerReference != nil && controllerReference.value != nil)
            payload[@"controller"] = controllerReference.value;
        OGPluginUIWeakReference *cellReference = event[@"cellReference"];
        if (cellReference != nil && cellReference.value != nil)
            payload[@"cell"] = cellReference.value;
        id result = nil;
        @autoreleasepool
        {
            NSString *kind = event[@"kind"];
            PyObject *callableResult = OGPythonCallHandler("ui_event", Py_BuildValue("(sN)", [kind UTF8String], OGPythonFromFoundation(payload)));
            if (callableResult != NULL)
            {
                result = OGPythonToFoundation(callableResult);
                Py_DECREF(callableResult);
            }
        }
        void (^completion)(id) = event[@"completion"];
        if (completion != nil)
        {
            dispatch_async(dispatch_get_main_queue(), ^
            {
                completion(result);
            });
        }
    }
    [[OGPythonRuntime sharedRuntime] performBlock:^
    {
        OGPluginUIDrainEvents();
    }];
}

void OGPluginUIEmitEvent(NSString *kind, id payload, id first, id second)
{
    if (!OGPythonRuntimeIsRunning())
    {
        if (second != nil)
        {
            void (^completion)(id) = second;
            dispatch_async(dispatch_get_main_queue(), ^
            {
                completion(nil);
            });
        }
        return;
    }
    NSMutableDictionary *event = [[NSMutableDictionary alloc] init];
    event[@"kind"] = kind ?: @"";
    NSMutableDictionary *payloadCopy = [payload isKindOfClass:[NSDictionary class]] ? [payload mutableCopy] : [NSMutableDictionary dictionary];
    if (![payload isKindOfClass:[NSDictionary class]] && payload != nil)
        payloadCopy[@"value"] = payload;
    id controller = payloadCopy[@"controller"];
    if (controller != nil)
    {
        OGPluginUIWeakReference *reference = [[OGPluginUIWeakReference alloc] init];
        reference.value = controller;
        event[@"controllerReference"] = reference;
        [payloadCopy removeObjectForKey:@"controller"];
    }
    id cell = payloadCopy[@"cell"];
    if (cell != nil)
    {
        OGPluginUIWeakReference *reference = [[OGPluginUIWeakReference alloc] init];
        reference.value = cell;
        event[@"cellReference"] = reference;
        [payloadCopy removeObjectForKey:@"cell"];
    }
    event[@"payload"] = payloadCopy;
    if (second != nil)
        event[@"completion"] = [second copy];
    pthread_mutex_lock(&OGPluginUIEventLock);
    if (OGPluginUIPendingEvents == nil)
    {
        OGPluginUIPendingEvents = [[NSMutableArray alloc] init];
        OGPluginUISynchronousEvents = [[NSMutableArray alloc] init];
    }
    NSMutableArray *queue = first != nil ? OGPluginUISynchronousEvents : OGPluginUIPendingEvents;
    [queue addObject:event];
    bool scheduled = OGPluginUIEventScheduled;
    OGPluginUIEventScheduled = true;
    pthread_mutex_unlock(&OGPluginUIEventLock);
    if (!scheduled)
        [[OGPythonRuntime sharedRuntime] performBlock:^
        {
            OGPluginUIDrainEvents();
        }];
}

void OGPluginUIEmitCanvasEvent(NSDictionary *payload)
{
    if (payload == nil)
        return;
    OGPluginUIEmitEvent(@"sdk_canvas", payload, nil, nil);
}

id OGPluginUISurfaceConfig(NSString *kind)
{
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x2000) == 0 || OGPythonRuntimeIsRunning() != 1)
        return nil;
    for (id item in OGPluginUIChatListSurfaces)
    {
        if ([item isKindOfClass:[NSDictionary class]] && [[item objectForKeyedSubscript:@"kind"] isEqualToString:kind])
            return item;
    }
    return nil;
}

Method OGPluginUISwizzle(Class cls, SEL selector, IMP replacement, IMP *original)
{
    Method method = class_getInstanceMethod(cls, selector);
    if (method == NULL)
        return NULL;
    if (original != NULL)
        *original = method_getImplementation(method);
    const char *types = method_getTypeEncoding(method);
    if (!class_addMethod(cls, selector, replacement, types))
    {
        Method current = class_getInstanceMethod(cls, selector);
        method_setImplementation(current, replacement);
    }
    return method;
}

void OGPluginUILayoutInput(UIViewController *controller)
{
    if (controller == nil)
        return;
    OGSDKInputHolder *holder = objc_getAssociatedObject(controller, &OGPluginUIInputLayoutKey);
    if (holder == nil)
        return;
    UIView *fieldBackground = OGPluginUIFindView(controller.view, @"fieldBackground");
    UIView *clippingContainer = OGPluginUIFindView(controller.view, @"inputFieldClippingContainer");
    if (fieldBackground == nil || clippingContainer == nil)
        return;
    CGRect sourceFrame = clippingContainer.frame;
    if (holder.adjusted && CGRectEqualToRect(sourceFrame, holder.appliedFrame))
        sourceFrame = holder.sourceFrame;
    holder.sourceFrame = sourceFrame;
    holder.adjusted = false;
    CGFloat rightEdge = CGRectGetMaxX(fieldBackground.frame) - 7.0f;
    NSArray *names = @[@"sendButton", @"micButton", @"broadcastButton", @"senderButton"];
    for (NSString *name in names)
    {
        UIView *view = OGPluginUIFindView(controller.view, name);
        if (view == nil || view.hidden || view.alpha <= 0.01f)
            continue;
        if (!CGRectIntersectsRect(view.frame, fieldBackground.frame))
            continue;
        CGFloat candidate = CGRectGetMinX(view.frame) - 5.0f;
        if (rightEdge > candidate)
            rightEdge = candidate;
    }
    NSUInteger buttonCount = holder.buttons.count;
    NSUInteger visibleCount = buttonCount > 3 ? 3 : buttonCount;
    CGFloat available = floorf((rightEdge - CGRectGetMinX(sourceFrame) - 75.0f) / 28.0f);
    if (available <= 0.0f)
        available = 0.0f;
    if ((CGFloat)visibleCount > available)
        visibleCount = (NSUInteger)available;
    CGFloat startX = rightEdge - (CGFloat)visibleCount * 28.0f;
    for (NSUInteger index = 0; index < holder.buttons.count; index++)
    {
        UIView *button = holder.buttons[index];
        button.hidden = index >= visibleCount;
        if (!button.hidden)
            button.frame = CGRectMake(startX + (CGFloat)index * 28.0f, CGRectGetMidY(fieldBackground.frame) - 13.0f, 28.0f, 28.0f);
    }
    if (visibleCount != 0)
    {
        CGFloat width = rightEdge - CGRectGetMinX(sourceFrame) - 3.0f;
        if (width > sourceFrame.size.width)
            width = sourceFrame.size.width;
        if (width < 0.0f)
            width = 0.0f;
        CGRect applied = CGRectMake(sourceFrame.origin.x, sourceFrame.origin.y, width, sourceFrame.size.height);
        clippingContainer.frame = applied;
        holder.appliedFrame = applied;
        holder.adjusted = true;
    }
    else
    {
        clippingContainer.frame = sourceFrame;
    }
}

void OGPluginUIChatTagPressed(id tag)
{
    if (![tag isKindOfClass:[NSDictionary class]])
        return;
    id chat = tag[@"chat"];
    id text = tag[@"text"];
    if (![chat isKindOfClass:[NSNumber class]] || [chat longLongValue] <= 0)
        return;
    if (![text isKindOfClass:[NSString class]] || [text length] > 0x20)
        return;
    id rank = tag[@"rank"];
    if (![rank isKindOfClass:[NSNumber class]])
        rank = @0;
    OGPluginUIEmitEvent(@"sdk_chat_tag", @{@"chat": chat, @"text": text, @"rank": rank}, nil, nil);
}

void OGPluginUIInputButtonPressed(UIViewController *controller, id value)
{
    if (controller == nil || value == nil || ![value isKindOfClass:[NSString class]] || [value length] == 0)
        return;
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x40) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    UIViewController<OGPluginUIConversationHost> *host = OGPluginUIHost(controller);
    int64_t peerId = host != nil ? [host pluginUIPeerId] : 0;
    NSDictionary *payload = @{
        @"id": value,
        @"controller": controller,
        @"context": @{@"peer_id": @(peerId)}
    };
    OGPluginUIEmitEvent(@"sdk_input", payload, nil, nil);
}

void OGPluginUIServiceMessageChanged(int64_t peerId, int32_t messageId)
{
    NSDictionary *info = @{@"peerId": @(peerId), @"messageId": @(messageId)};
    dispatch_async(dispatch_get_main_queue(), ^
    {
        [[NSNotificationCenter defaultCenter] postNotificationName:OGPluginUIServiceMessageDidChangeNotification object:nil userInfo:info];
    });
}

static OGPluginUIChatListSurfaceHost *OGPluginUIChatListSurfaceHostForController(UIViewController *controller, bool create)
{
    if (controller == nil)
        return nil;
    OGPluginUIChatListSurfaceHost *host = objc_getAssociatedObject(controller, &OGPluginUIChatListSurfaceHostKey);
    if (host == nil && create)
    {
        host = [[OGPluginUIChatListSurfaceHost alloc] init];
        host.controller = controller;
        host.visible = 1;
        objc_setAssociatedObject(controller, &OGPluginUIChatListSurfaceHostKey, host, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (OGPluginUIChatListSurfaceOwners == nil)
            OGPluginUIChatListSurfaceOwners = TGWeakObjectHashTable();
        [OGPluginUIChatListSurfaceOwners addObject:host];
    }
    return host;
}

void OGPluginUIChatListSurfacesUpdate(UIViewController *controller, UITableView *tableView)
{
    if (controller == nil || ![NSThread isMainThread])
        return;
    OGPluginUIChatListSurfaceHost *host = OGPluginUIChatListSurfaceHostForController(controller, true);
    [host setTableView:tableView];
    [host refresh];
}

NSArray *OGPluginUIChatListSurfacesRightBarItems(UIViewController *controller, NSArray *items)
{
    if (controller != nil && [NSThread isMainThread])
    {
        OGPluginUIChatListSurfaceHost *host = OGPluginUIChatListSurfaceHostForController(controller, true);
        return [host rightBarItems:items];
    }
    return items;
}

void OGPluginUIChatListSurfacesVisibility(UIViewController *controller, bool visible)
{
    if (controller == nil || ![NSThread isMainThread])
        return;
    OGPluginUIChatListSurfaceHost *host = objc_getAssociatedObject(controller, &OGPluginUIChatListSurfaceHostKey);
    if (host == nil)
        return;
    host.visible = visible;
    host.bellButton.hidden = !visible;
    host.loadPanel.hidden = !visible;
    [host.loadPanel setActive:visible tableView:host.tableView];
}

CGFloat OGPluginUIChatListSurfacesSectionHeight(UIViewController *controller)
{
    CGFloat height = 0.0f;
    if (controller == nil)
        return height;
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x2000) == 0 || OGPythonRuntimeIsRunning() != 1)
        return height;
    if (OGPluginUISurfaceConfig(@"promo") != nil)
        height += 78.0f;
    if (OGPluginUISurfaceConfig(@"pills") != nil)
        height += 46.0f;
    return height;
}

static UIColor *OGPluginUISurfaceColorFromNumber(NSNumber *value)
{
    unsigned int color = [value unsignedIntegerValue];
    return [UIColor colorWithRed:(CGFloat)((color >> 16) & 0xff) / 255.0f
                           green:(CGFloat)((color >> 8) & 0xff) / 255.0f
                            blue:(CGFloat)(color & 0xff) / 255.0f
                           alpha:1.0f];
}

UIView *OGPluginUIChatListSurfacesSectionView(UIViewController *controller, UIView *original, CGFloat y, CGFloat width)
{
    CGFloat height = OGPluginUIChatListSurfacesSectionHeight(controller);
    if (height <= 0.0f)
        return original;
    OGPluginUIChatListSurfaceHost *host = OGPluginUIChatListSurfaceHostForController(controller, true);
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, width, height + y)];
    container.backgroundColor = [UIColor clearColor];
    CGFloat offset = 0.0f;
    id promo = OGPluginUISurfaceConfig(@"promo");
    if (promo != nil)
    {
        CGFloat promoWidth = MAX(width - 16.0f, 80.0f);
        UIView *promoView = [[UIView alloc] initWithFrame:CGRectMake(8.0f, 5.0f, promoWidth, 68.0f)];
        promoView.backgroundColor = [UIColor colorWithRed:0.92f green:0.95f blue:0.99f alpha:1.0f];
        promoView.layer.cornerRadius = 10.0f;
        CGFloat labelWidth = MAX(width - 90.0f, 40.0f);
        UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(12.0f, 7.0f, labelWidth, 22.0f)];
        titleLabel.text = promo[@"title"];
        titleLabel.font = [UIFont boldSystemFontOfSize:15.0f];
        titleLabel.backgroundColor = [UIColor clearColor];
        [promoView addSubview:titleLabel];
        UILabel *subtitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(12.0f, 30.0f, labelWidth, 30.0f)];
        subtitleLabel.text = promo[@"subtitle"];
        subtitleLabel.font = [UIFont systemFontOfSize:12.0f];
        subtitleLabel.numberOfLines = 2;
        subtitleLabel.backgroundColor = [UIColor clearColor];
        [promoView addSubview:subtitleLabel];
        id identifier = promo[@"id"];
        UIButton *tap = [host createButtonWithIdentifier:identifier action:@"tap" title:@""];
        tap.backgroundColor = [UIColor clearColor];
        tap.frame = CGRectMake(0.0f, 0.0f, promoView.bounds.size.width - 44.0f, promoView.bounds.size.height);
        [promoView addSubview:tap];
        UIButton *close = [host createButtonWithIdentifier:identifier action:@"close" title:@"×"];
        close.frame = CGRectMake(promoView.bounds.size.width - 42.0f, 15.0f, 30.0f, 30.0f);
        [promoView addSubview:close];
        [container addSubview:promoView];
        offset = 78.0f;
    }
    id pills = OGPluginUISurfaceConfig(@"pills");
    if (pills != nil)
    {
        UIScrollView *scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0.0f, offset, width, 46.0f)];
        scrollView.showsHorizontalScrollIndicator = NO;
        CGFloat x = 10.0f;
        id identifier = pills[@"id"];
        id items = pills[@"items"];
        for (id item in items)
        {
            if (![item isKindOfClass:[NSDictionary class]])
                continue;
            NSString *title = item[@"title"];
            id icon = item[@"icon"];
            NSString *label = nil;
            if ([icon isKindOfClass:[NSString class]] && [icon length] != 0)
                label = [NSString stringWithFormat:@"%@  %@", icon, title];
            else
                label = title;
            if (![label isKindOfClass:[NSString class]])
                label = @"";
            id itemIdentifier = item[@"id"];
            NSString *action = [itemIdentifier isKindOfClass:[NSString class]] ? [@"pill:" stringByAppendingString:itemIdentifier] : nil;
            UIButton *pill = [host createButtonWithIdentifier:identifier action:action title:label];
            CGFloat pillWidth = MIN(220.0f, MAX(80.0f, (CGFloat)label.length * 7.5f + 24.0f));
            pill.frame = CGRectMake(x, 8.0f, pillWidth, 28.0f);
            pill.layer.cornerRadius = 14.0f;
            UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:host action:@selector(reorderPill:)];
            hold.minimumPressDuration = 0.4;
            [pill addGestureRecognizer:hold];
            id colors = item[@"colors"];
            if ([colors isKindOfClass:[NSArray class]] && [colors count] == 2 &&
                [colors[0] isKindOfClass:[NSNumber class]] && [colors[1] isKindOfClass:[NSNumber class]])
            {
                UIColor *first = OGPluginUISurfaceColorFromNumber(colors[0]);
                UIColor *second = OGPluginUISurfaceColorFromNumber(colors[1]);
                CAGradientLayer *gradient = [CAGradientLayer layer];
                gradient.frame = pill.bounds;
                gradient.colors = @[(id)first.CGColor, (id)second.CGColor];
                gradient.startPoint = CGPointMake(0.0f, 0.5f);
                gradient.endPoint = CGPointMake(1.0f, 0.5f);
                [pill.layer insertSublayer:gradient atIndex:0];
                pill.backgroundColor = [UIColor clearColor];
                pill.layer.masksToBounds = YES;
            }
            [scrollView addSubview:pill];
            x += pillWidth + 8.0f;
        }
        scrollView.contentSize = CGSizeMake(x, 46.0f);
        [container addSubview:scrollView];
        offset += 46.0f;
    }
    if (original != nil && y > 0.0f)
    {
        original.frame = CGRectMake(0.0f, offset, width, y);
        [container addSubview:original];
    }
    return container;
}

void OGPluginUIPlayerTrackChangedWithAudio(NSString *key, NSString *title, NSString *artist, double duration, bool voice, NSString *audioPath)
{
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x800) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    NSMutableDictionary *payload = [@{
        @"key": key != nil ? key : @"",
        @"title": title != nil ? title : @"",
        @"artist": artist != nil ? artist : @"",
        @"duration": @(duration),
        @"voice": @(voice)
    } mutableCopy];
    if (!voice && audioPath.length != 0)
        payload[@"audio_path"] = audioPath;
    OGPluginUIEmitEvent(@"sdk_player", payload, nil, nil);
}

void OGPluginUIPlayerLyricsRequested(NSString *key, NSString *title, NSString *artist, double duration)
{
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x800) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    NSDictionary *payload = @{
        @"action": @"lyrics",
        @"key": key != nil ? key : @"",
        @"title": title != nil ? title : @"",
        @"artist": artist != nil ? artist : @"",
        @"duration": @(duration),
        @"voice": @false
    };
    OGPluginUIEmitEvent(@"sdk_player", payload, nil, nil);
}

void OGPluginUIBrowserLinkAsync(NSString *url, void (^completion)(NSDictionary *outcome))
{
    __sync_synchronize();
    if (url.length != 0 && (OGPluginUIInterestMask & 0x10) != 0 && OGPythonRuntimeIsRunning() != 0)
    {
        void (^callback)(id) = ^(id result)
        {
            if (completion == nil)
                return;
            if ([result isKindOfClass:[NSDictionary class]])
                completion(result);
            else
                completion(nil);
        };
        OGPluginUIEmitEvent(@"browser", @{@"url": url}, nil, callback);
        return;
    }
    if (completion != nil)
        completion(nil);
}

void OGPluginUIProfileAction(UIViewController *controller, NSString *target, NSString *gesture, bool primary)
{
    if (![NSThread isMainThread])
        return;
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x1000) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    if (![controller conformsToProtocol:@protocol(OGPluginUIProfileHost)] || target.length == 0)
        return;
    id generation = objc_getAssociatedObject(controller, &OGPluginUIProfileGenerationKey);
    if (generation == nil)
        return;
    int64_t peerId = [(UIViewController<OGPluginUIProfileHost> *)controller pluginUIProfilePeerId];
    if (peerId <= 0)
        return;
    NSDictionary *payload = @{
        @"peer": @(peerId),
        @"id": target,
        @"gesture": gesture != nil ? gesture : @"tap",
        @"button": @(primary),
        @"sdkGeneration": generation
    };
    OGPluginUIEmitEvent(@"sdk_profile_action", payload, nil, nil);
}

void OGPluginUIProfileEditEvent(UIViewController *controller, NSDictionary *event)
{
    if (![NSThread isMainThread])
        return;
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x10000) == 0 || OGPythonRuntimeIsRunning() != 1)
        return;
    if (![controller conformsToProtocol:@protocol(OGPluginUIProfileHost)] || ![event isKindOfClass:[NSDictionary class]])
        return;
    id generation = objc_getAssociatedObject(controller, &OGPluginUIProfileGenerationKey);
    if (generation == nil)
        return;
    int64_t peerId = [(UIViewController<OGPluginUIProfileHost> *)controller pluginUIProfilePeerId];
    if (peerId <= 0)
        return;
    NSMutableDictionary *payload = [@{
        @"peer": @(peerId),
        @"sdkGeneration": generation
    } mutableCopy];
    NSArray *keys = @[@"target", @"id", @"gesture", @"to_index", @"height"];
    for (NSString *key in keys)
    {
        id value = event[key];
        if (value == nil)
            continue;
        if ([key isEqualToString:@"target"] || [key isEqualToString:@"id"] || [key isEqualToString:@"gesture"])
        {
            if ([value isKindOfClass:[NSString class]] && [value length] < 0x81)
                payload[key] = value;
        }
        else if ([value isKindOfClass:[NSNumber class]])
        {
            payload[key] = value;
        }
    }
    OGPluginUIEmitEvent(@"sdk_profile_edit", payload, nil, nil);
}

@implementation OGPluginUIBridge

+ (void)setInterestMask:(uint32_t)mask
{
    uint32_t previous = OGPluginUIInterestMask;
    OGPluginUIInterestMask = mask;
    __sync_synchronize();
    OGPluginMusicSpectrumSetActive((mask & 0x4000) != 0);
    if ((((mask & 8) != 0) && ((previous & 8) == 0)) || (((mask & 0x400) != 0) && ((previous & 0x400) == 0)))
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            UIViewController *controller = OGPluginUITopController();
            UIViewController<OGPluginUIConversationHost> *host = OGPluginUIHost(controller);
            if (host != nil)
            {
                OGPluginUIConversationEvent(host, OGPluginUIConversationPhaseResume, false);
                OGPluginUIConversationEvent(host, OGPluginUIConversationPhaseVisible, false);
            }
        });
    }
    if ((mask & 1) != 0)
    {
        if ((previous & 1) == 0)
        {
            dispatch_async(dispatch_get_main_queue(), ^
            {
                OGPluginUIBindVisibleMessageCells();
            });
        }
    }
    else if ((previous & 1) != 0)
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            OGPluginUIUnbindVisibleMessageCells();
        });
    }
    if (((mask & 4) != 0) && ((previous & 4) == 0))
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            UIViewController *controller = OGPluginUITopController();
            OGPluginUISettingsEvent(controller, OGPluginUIConversationPhaseResume);
            OGPluginUISettingsEvent(controller, OGPluginUIConversationPhaseVisible);
        });
    }
    if (((mask & 2) != 0) && ((previous & 2) == 0))
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            UIViewController *controller = OGPluginUITopController();
            OGPluginUIProfileEvent(controller, OGPluginUIConversationPhaseResume);
            OGPluginUIProfileEvent(controller, OGPluginUIConversationPhaseVisible);
        });
    }
    if (((mask & 0x80) != 0) && ((previous & 0x80) == 0))
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            UIViewController *controller = OGPluginUITopController();
            OGPluginUIProfileEvent(controller, OGPluginUIConversationPhaseResume);
            OGPluginUIProfileEvent(controller, OGPluginUIConversationPhaseVisible);
        });
    }
    if (((mask & 0x40) != 0) && ((previous & 0x40) == 0))
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            UIViewController *controller = OGPluginUITopController();
            UIViewController<OGPluginUIConversationHost> *host = OGPluginUIHost(controller);
            if (host != nil)
            {
                OGPluginUIConversationEvent(host, OGPluginUIConversationPhaseResume, false);
                OGPluginUIConversationEvent(host, OGPluginUIConversationPhaseVisible, false);
            }
        });
    }
    if (((mask & 0x100) != 0) && ((previous & 0x100) == 0))
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [OGPluginSDKDecoration installDialogBindings];
        });
    }
    if (((mask & 0x40000) != 0) && ((previous & 0x40000) == 0))
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            UIViewController *controller = OGPluginUITopController();
            if ([controller conformsToProtocol:@protocol(OGPluginUIDialogsHost)])
            {
                OGPluginUIDialogsEvent(controller, OGPluginUIConversationPhaseResume);
                OGPluginUIDialogsEvent(controller, OGPluginUIConversationPhaseVisible);
            }
        });
    }
    if (((previous ^ mask) & 0x80000) != 0)
    {
        dispatch_async(dispatch_get_main_queue(), ^
        {
            UIViewController *controller = OGPluginUITopController();
            if ([controller conformsToProtocol:@protocol(OGPluginUIChatHeaderHost)])
                OGPluginUIChatHeaderUpdated(controller);
            if (OGPluginUIChatHeaderControllers != nil)
            {
                for (id item in [OGPluginUIChatHeaderControllers allObjects])
                {
                    if (item != controller)
                        OGPluginUIChatHeaderUpdated(item);
                }
            }
        });
    }
}

+ (void)setSynchronousMask:(uint32_t)mask changed:(uint32_t)changed
{
    if (changed & 1)
        OGPluginUISynchronousCounters[0]++;
    if (changed & 8)
        OGPluginUISynchronousCounters[1]++;
    if (changed & 2)
        OGPluginUISynchronousCounters[2]++;
    if (changed & 4)
        OGPluginUISynchronousCounters[3]++;
    if (changed & 0x40000)
        OGPluginUISynchronousCounters[4]++;
    if (changed & 0x80000)
        OGPluginUISynchronousCounters[5]++;
    OGPluginUISynchronousMask = mask;
    __sync_synchronize();
}

+ (void)setChatListSurfaces:(NSArray *)surfaces
{
    if (![NSThread isMainThread])
    {
        NSArray *copy = [surfaces copy];
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [self setChatListSurfaces:copy];
        });
        return;
    }
    NSMutableArray *filtered = [[NSMutableArray alloc] init];
    for (id item in surfaces)
    {
        if (![item isKindOfClass:[NSDictionary class]])
            continue;
        id identifier = item[@"id"];
        id kind = item[@"kind"];
        if ([identifier isKindOfClass:[NSString class]] && [kind isKindOfClass:[NSString class]])
            [filtered addObject:item];
    }
    NSArray *snapshot = [filtered copy];
    if (OGPluginUIChatListSurfaces != nil && [snapshot isEqualToArray:OGPluginUIChatListSurfaces])
        return;
    OGPluginUIChatListSurfaces = snapshot;
    if (OGPluginUIChatListSurfaceOwners != nil)
    {
        for (id owner in [OGPluginUIChatListSurfaceOwners allObjects])
        {
            if ([owner respondsToSelector:@selector(refresh)])
                [owner performSelector:@selector(refresh)];
            id controller = [owner respondsToSelector:@selector(controller)] ? [owner performSelector:@selector(controller)] : nil;
            if (controller != nil && [controller respondsToSelector:@selector(onegramRefreshChatListSurfaceHeader)])
                [controller performSelector:@selector(onegramRefreshChatListSurfaceHeader)];
            id tableView = [owner respondsToSelector:@selector(tableView)] ? [owner performSelector:@selector(tableView)] : nil;
            if (tableView != nil && [tableView respondsToSelector:@selector(window)] && [tableView window] != nil)
                [tableView performSelector:@selector(reloadData)];
        }
    }
}

+ (void)trackConversationController:(UIViewController *)controller
{
    if (controller != nil)
        objc_setAssociatedObject(controller, &OGPluginUITrackedConversationKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

+ (void)untrackConversationController:(UIViewController *)controller
{
    if (controller != nil)
        objc_setAssociatedObject(controller, &OGPluginUITrackedConversationKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

+ (bool)validateMessageCell:(UIView *)cell controller:(UIViewController *)controller generation:(NSNumber *)generation messageId:(int32_t)messageId
{
    if (![NSThread isMainThread] || generation == nil)
        return false;
    UIViewController<OGPluginUIConversationHost> *host = OGPluginUIHost(controller);
    if (host == nil)
        return false;
    id bound = objc_getAssociatedObject(cell, &OGPluginUIMessageGenerationKey);
    if (![generation isEqual:bound])
        return false;
    return [host pluginUIMessageIdForCell:cell] == messageId;
}

+ (bool)validateDialogCell:(UIView *)cell generation:(NSNumber *)generation
{
    if (![NSThread isMainThread] || generation == nil)
        return false;
    id bound = objc_getAssociatedObject(cell, &OGPluginUIDialogGenerationKey);
    return [generation isEqual:bound];
}

+ (bool)validateProfileController:(UIViewController *)controller generation:(NSNumber *)generation
{
    if (![NSThread isMainThread] || generation == nil)
        return false;
    id bound = objc_getAssociatedObject(controller, &OGPluginUIProfileGenerationKey);
    return [generation isEqual:bound];
}

+ (void)updateInputText:(NSString *)text controller:(UIViewController *)controller
{
    if (controller == nil)
        return;
    NSString *value = [text isKindOfClass:[NSString class]] ? [text copy] : @"";
    objc_setAssociatedObject(controller, &OGPluginUIInputTextKey, value, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __sync_synchronize();
    if ((OGPluginUIInterestMask & 0x8000) != 0 && OGPythonRuntimeIsRunning() == 1)
    {
        NSDictionary *payload = @{@"controller": controller, @"text": value};
        OGPluginUIEmitEvent(@"compat_input_text", payload, nil, nil);
    }
}

+ (NSString *)inputTextSnapshotForController:(UIViewController *)controller
{
    NSString *value = objc_getAssociatedObject(controller, &OGPluginUIInputTextKey);
    return value != nil ? value : @"";
}

+ (int64_t)peerIdForConversationController:(UIViewController *)controller
{
    return [OGPluginUIHost(controller) pluginUIPeerId];
}

+ (NSArray *)messagesForConversationController:(UIViewController *)controller
{
    return [OGPluginUIHost(controller) pluginUIMessages] ?: @[];
}

+ (NSArray *)visibleMessageCellsForConversationController:(UIViewController *)controller
{
    return [OGPluginUIHost(controller) pluginUIVisibleMessageCells] ?: @[];
}

+ (NSArray *)inputFrameForConversationController:(UIViewController *)controller
{
    UIViewController<OGPluginUIConversationHost> *host = OGPluginUIHost(controller);
    CGRect frame = host != nil ? [host pluginUIInputFrame] : CGRectZero;
    return @[@(frame.origin.x), @(frame.origin.y), @(frame.size.width), @(frame.size.height)];
}

+ (void)applyMessageCellState:(NSDictionary *)state toCell:(UIView *)cell controller:(UIViewController *)controller
{
    if (![NSThread isMainThread])
    {
        __weak UIView *weakCell = cell;
        __weak UIViewController *weakController = controller;
        NSDictionary *copy = [state copy];
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [self applyMessageCellState:copy toCell:weakCell controller:weakController];
        });
        return;
    }
    UIViewController<OGPluginUIConversationHost> *host = OGPluginUIHost(controller);
    if (host == nil)
        return;
    if (objc_getAssociatedObject(cell, &OGPluginUIMessageGenerationKey) == nil)
        return;
    int64_t peerId = [host pluginUIPeerId];
    int32_t messageId = [host pluginUIMessageIdForCell:cell];
    OGPluginUIMessageCellState parsed = OGPluginUIParseState(state);
    [host pluginUIApplyMessageCellState:parsed toCell:cell];
    [OGPluginSDKDecoration baseMessageStateDidChange:cell controller:host];
    if (messageId != 0 && OGPluginUISetHeight(peerId, messageId, parsed.height))
        [[OGPluginUIFrameInvalidator shared] invalidateController:host];
}

+ (void)scrollConversationController:(UIViewController *)controller byX:(CGFloat)dx y:(CGFloat)dy animated:(bool)animated
{
    [OGPluginUIHost(controller) pluginUIScrollByX:dx y:dy animated:animated];
}

+ (int64_t)peerIdForProfileController:(UIViewController *)controller
{
    return [controller conformsToProtocol:@protocol(OGPluginUIProfileHost)] ? [(UIViewController<OGPluginUIProfileHost> *)controller pluginUIProfilePeerId] : 0;
}

+ (void)showQRCodeForText:(NSString *)text title:(NSString *)title inController:(UIViewController *)controller
{
    if (text.length == 0 || controller.navigationController == nil)
        return;
    static const char source[] =
#include "../thirdparty/RMIntro/platform/ios/TGIOS6QRCodeJavaScript.inc"
    ;
    NSString *script = [[NSString alloc] initWithBytes:source length:sizeof(source) - 1 encoding:NSUTF8StringEncoding];
    NSMutableString *payload = [[NSMutableString alloc] initWithString:@"['"];
    for (NSUInteger index = 0; index < text.length; index++)
    {
        unichar character = [text characterAtIndex:index];
        if (character < 32 || character == 39 || character == 92 || character == 60 || character == 0x2028 || character == 0x2029)
            [payload appendFormat:@"\\u%04x", character];
        else
            [payload appendFormat:@"%C", character];
    }
    [payload appendString:@"']"];
    UIViewController *screen = [[UIViewController alloc] init];
    screen.title = title;
    UIWebView *webView = [[UIWebView alloc] initWithFrame:controller.view.bounds];
    webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    screen.view = webView;
    NSString *html = [NSString stringWithFormat:@"<html><head><meta name='viewport' content='width=device-width,initial-scale=1'></head><body style='margin:0;background:white'><canvas id='qr'></canvas><script>%@;var q=new QRCode(0,QRErrorCorrectLevel.M);q.addData((%@)[0]);q.make();var n=q.getModuleCount(),s=Math.max(1,Math.floor((innerWidth-48)/(n+8))),c=document.getElementById('qr'),z=(n+8)*s;c.width=z;c.height=z;c.style.position='absolute';c.style.left=((innerWidth-z)/2)+'px';c.style.top=Math.max(24,(innerHeight-z)/2)+'px';var x=c.getContext('2d');x.fillStyle='white';x.fillRect(0,0,z,z);x.fillStyle='black';for(var r=0;r<n;r++)for(var k=0;k<n;k++)if(q.isDark(r,k))x.fillRect((k+4)*s,(r+4)*s,s,s);</script></body></html>", script, payload];
    [webView loadHTMLString:html baseURL:nil];
    [controller.navigationController pushViewController:screen animated:true];
}

+ (void)installOverlayView:(UIView *)view inController:(UIViewController *)controller
{
    if (![controller conformsToProtocol:@protocol(OGPluginUIOverlayHost)] || view == nil)
        return;
    UIView *container = [(UIViewController<OGPluginUIOverlayHost> *)controller pluginUIOverlayContainer];
    if (container == nil)
        return;
    CGRect frame = container.bounds;
    if ([controller conformsToProtocol:@protocol(OGPluginUIProfileHost)] || [controller conformsToProtocol:@protocol(OGPluginUISettingsHost)])
    {
        UINavigationController *navigation = controller.navigationController;
        if (navigation != nil && !navigation.navigationBarHidden)
        {
            CGRect bar = [navigation.navigationBar convertRect:navigation.navigationBar.bounds toView:container];
            CGFloat top = MIN(CGRectGetMaxY(frame), MAX(CGRectGetMinY(frame), CGRectGetMaxY(bar)));
            frame.size.height = MAX(0.0f, CGRectGetMaxY(frame) - top);
            frame.origin.y = top;
        }
    }
    view.frame = frame;
    view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [container addSubview:view];
}


+ (void)applyHeaderSubtitle:(NSString *)subtitle controller:(UIViewController *)controller
{
    if (![NSThread isMainThread] || ![controller conformsToProtocol:@protocol(OGPluginUIChatHeaderHost)] || ![controller isViewLoaded])
        return;
    NSString *value = [subtitle isKindOfClass:[NSString class]] ? subtitle : nil;
    if (value != nil)
    {
        if (OGPluginUIChatHeaderControllers == nil)
            OGPluginUIChatHeaderControllers = TGWeakObjectHashTable();
        [OGPluginUIChatHeaderControllers addObject:controller];
    }
    else if (OGPluginUIChatHeaderControllers != nil)
    {
        [OGPluginUIChatHeaderControllers removeObject:controller];
    }
    [(UIViewController<OGPluginUIChatHeaderHost> *)controller pluginUIApplyHeaderSubtitle:value];
}

+ (void)openProfileForConversationController:(UIViewController *)controller
{
    if (![NSThread isMainThread] || ![controller conformsToProtocol:@protocol(OGPluginUIChatHeaderHost)] || ![controller isViewLoaded])
        return;
    if (controller.view.window == nil)
        return;
    [(UIViewController<OGPluginUIChatHeaderHost> *)controller pluginUIOpenProfile];
}

+ (id)installFloatingScene:(id)scene identifier:(NSString *)identifier size:(float)size offsetX:(float)offsetX offsetY:(float)offsetY inController:(UIViewController *)controller
{
    if (identifier.length == 0 || ![controller conformsToProtocol:@protocol(OGPluginUIConversationHost)])
        return nil;
    OGPluginUIFloatingView *view = [[OGPluginUIFloatingView alloc] initWithDescription:scene identifier:identifier size:size offsetX:offsetX offsetY:offsetY];
    [self installOverlayView:view inController:controller];
    return view.superview != nil ? view : nil;
}

+ (id)presentScene:(id)scene identifier:(NSString *)identifier hint:(NSString *)hint inController:(UIViewController *)controller
{
    UIWindow *window = controller.view.window;
    if (window == nil || identifier.length == 0 || ![controller conformsToProtocol:@protocol(OGPluginUIConversationHost)])
        return nil;
    OGPluginUIPresentedScene *view = [[OGPluginUIPresentedScene alloc] initWithDescription:scene identifier:identifier hint:hint];
    view.frame = window.bounds;
    view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [window addSubview:view];
    return view;
}

@end

#endif
