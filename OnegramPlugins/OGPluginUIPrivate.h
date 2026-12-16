#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "OGPluginUI.h"

FOUNDATION_EXPORT id OGPluginUISurfaceConfig(NSString *kind);
FOUNDATION_EXPORT void OGPluginUIEmitEvent(NSString *kind, id payload, id first, id second);
FOUNDATION_EXPORT void OGPluginUIEmitCanvasEvent(NSDictionary *payload);
FOUNDATION_EXPORT void OGPluginUIChatTagPressed(id tag);
FOUNDATION_EXPORT void OGPluginUIInputButtonPressed(UIViewController *controller, id value);
FOUNDATION_EXPORT Method OGPluginUISwizzle(Class cls, SEL selector, IMP replacement, IMP *original);
FOUNDATION_EXPORT void OGPluginUILayoutInput(UIViewController *controller);
FOUNDATION_EXPORT void OGPluginUIServiceMessageChanged(int64_t peerId, int32_t messageId);
FOUNDATION_EXPORT void OGPluginUIConversationEvent(UIViewController<OGPluginUIConversationHost> *controller, OGPluginUIConversationPhase phase, bool backward);
FOUNDATION_EXPORT void OGPluginUIProfileEvent(UIViewController *controller, OGPluginUIConversationPhase phase);
FOUNDATION_EXPORT void OGPluginUISettingsEvent(UIViewController *controller, OGPluginUIConversationPhase phase);
FOUNDATION_EXPORT void OGPluginUIDialogsEvent(UIViewController *controller, OGPluginUIConversationPhase phase);
FOUNDATION_EXPORT void OGPluginUIChatHeaderUpdated(UIViewController *controller);
FOUNDATION_EXPORT void OGPluginUIMessageCellBind(UIViewController<OGPluginUIConversationHost> *controller, NSDictionary *payload);
FOUNDATION_EXPORT void OGPluginUIMessageCellUnbind(UIViewController<OGPluginUIConversationHost> *controller, UIView *cell);
FOUNDATION_EXPORT void OGPluginUIDialogCellBind(UIView *cell, UIViewController *controller, NSDictionary *dialog);
FOUNDATION_EXPORT void OGPluginUIDialogCellUnbind(UIView *cell);

FOUNDATION_EXPORT char OGPluginUIMessageGenerationKey;
FOUNDATION_EXPORT char OGPluginUIDialogGenerationKey;
FOUNDATION_EXPORT char OGPluginUIProfileGenerationKey;
FOUNDATION_EXPORT char OGPluginUITrackedConversationKey;
FOUNDATION_EXPORT char OGPluginUIInputTextKey;
FOUNDATION_EXPORT char OGPluginUIInputLayoutKey;

#endif
