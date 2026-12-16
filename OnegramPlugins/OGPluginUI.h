#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, OGPluginUIConversationPhase)
{
    OGPluginUIConversationPhaseCreate = 0,
    OGPluginUIConversationPhaseResume = 1,
    OGPluginUIConversationPhaseVisible = 2,
    OGPluginUIConversationPhasePause = 3,
    OGPluginUIConversationPhaseHidden = 4,
    OGPluginUIConversationPhaseDestroy = 5
};

typedef NS_OPTIONS(uint32_t, OGPluginUIInterest)
{
    OGPluginUIInterestMessageCells = 1 << 0,
    OGPluginUIInterestProfile = 1 << 1,
    OGPluginUIInterestSettings = 1 << 2,
    OGPluginUIInterestConversation = 1 << 3,
    OGPluginUIInterestBrowser = 1 << 4,
    OGPluginUIInterestSendMessages = 1 << 5,
    OGPluginUIInterestSDKInput = 1 << 6,
    OGPluginUIInterestSDKProfile = 1 << 7,
    OGPluginUIInterestSDKDialog = 1 << 8,
    OGPluginUIInterestServiceMessages = 1 << 9,
    OGPluginUIInterestFloating = 1 << 10,
    OGPluginUIInterestSDKPlayer = 1 << 11,
    OGPluginUIInterestSDKProfileAction = 1 << 12,
    OGPluginUIInterestSDKChatListSurfaces = 1 << 13,
    OGPluginUIInterestSDKPlayerSpectrum = 1 << 14,
    OGPluginUIInterestCompatInput = 1 << 15,
    OGPluginUIInterestSDKProfileEdit = 1 << 16,
    OGPluginUIInterestSDKProfileRows = 1 << 17
};

typedef NS_OPTIONS(uint32_t, OGPluginUIMessageCollapse)
{
    OGPluginUIMessageCollapseTop = 1 << 0,
    OGPluginUIMessageCollapseBottom = 1 << 1
};

typedef struct
{
    CGFloat alpha;
    bool hidden;
    CGFloat translationX;
    CGFloat translationY;
    CGFloat scaleX;
    CGFloat scaleY;
    CGFloat height;
} OGPluginUIMessageCellState;

FOUNDATION_EXPORT NSString *const OGPluginUIPayloadCellKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadMessageKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadMessageIdKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadIndexKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadCollapseKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadFrameKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadHeightKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadContentFrameKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadFirstInChatKey;
FOUNDATION_EXPORT NSString *const OGPluginUIPayloadLastInChatListKey;

@protocol OGPluginUIOverlayHost <NSObject>

- (UIView *)pluginUIOverlayContainer;

@end

@protocol OGPluginUIProfileHost <OGPluginUIOverlayHost>

- (int64_t)pluginUIProfilePeerId;

@end

@protocol OGPluginUISettingsHost <OGPluginUIOverlayHost>

- (bool)pluginUIOpenSettingsItem:(NSInteger)identifier;

@end

@protocol OGPluginUIConversationHost <OGPluginUIOverlayHost>

- (int64_t)pluginUIPeerId;
- (bool)pluginUIPreviewMode;
- (NSArray *)pluginUIMessages;
- (NSArray *)pluginUIVisibleMessageCells;
- (int32_t)pluginUIMessageIdForCell:(UIView *)cell;
- (CGRect)pluginUIInputFrame;
- (void)pluginUIApplyMessageCellState:(OGPluginUIMessageCellState)state toCell:(UIView *)cell;
- (void)pluginUIInvalidateItemLayout;
- (void)pluginUIScrollByX:(CGFloat)dx y:(CGFloat)dy animated:(bool)animated;

@end

@protocol OGPluginUIChatHeaderHost <OGPluginUIConversationHost>

- (NSString *)pluginUIHeaderStatus;
- (NSString *)pluginUIHeaderTypingStatus;
- (void)pluginUIApplyHeaderSubtitle:(NSString *)subtitle;
- (void)pluginUIOpenProfile;

@end

@protocol OGPluginUIDialogsHost <OGPluginUIOverlayHost>

- (bool)pluginUIDialogsOnlySelect;

@end

FOUNDATION_EXPORT bool OGPluginUIWants(OGPluginUIInterest interest);
FOUNDATION_EXPORT NSString *const OGPluginUIServiceMessageDidChangeNotification;
FOUNDATION_EXPORT bool OGPluginUIConversationsEnabled(void);
FOUNDATION_EXPORT void OGPluginUIConversationEvent(UIViewController<OGPluginUIConversationHost> *controller, OGPluginUIConversationPhase phase, bool backward);
FOUNDATION_EXPORT void OGPluginUIMessageCellBind(UIViewController<OGPluginUIConversationHost> *controller, NSDictionary *payload);
FOUNDATION_EXPORT void OGPluginUIMessageCellUnbind(UIViewController<OGPluginUIConversationHost> *controller, UIView *cell);
FOUNDATION_EXPORT bool OGPluginUIMessageHeight(int64_t peerId, int32_t messageId, CGFloat *height);
FOUNDATION_EXPORT void OGPluginUISettingsEvent(UIViewController *controller, OGPluginUIConversationPhase phase);
FOUNDATION_EXPORT void OGPluginUIProfileEvent(UIViewController *controller, OGPluginUIConversationPhase phase);
FOUNDATION_EXPORT bool OGPluginUIChatHeaderAvatarPressed(UIViewController *controller, SEL selector);
FOUNDATION_EXPORT void OGPluginUIChatListSurfacesUpdate(UIViewController *controller, UITableView *tableView);
FOUNDATION_EXPORT NSArray *OGPluginUIChatListSurfacesRightBarItems(UIViewController *controller, NSArray *items);
FOUNDATION_EXPORT void OGPluginUIChatListSurfacesVisibility(UIViewController *controller, bool visible);
FOUNDATION_EXPORT CGFloat OGPluginUIChatListSurfacesSectionHeight(UIViewController *controller);
FOUNDATION_EXPORT UIView *OGPluginUIChatListSurfacesSectionView(UIViewController *controller, UIView *original, CGFloat y, CGFloat width);
FOUNDATION_EXPORT void OGPluginUIPlayerTrackChangedWithAudio(NSString *key, NSString *title, NSString *artist, double duration, bool voice, NSString *audioPath);
FOUNDATION_EXPORT void OGPluginUIPlayerLyricsRequested(NSString *key, NSString *title, NSString *artist, double duration);
FOUNDATION_EXPORT bool OGPluginUIServiceMessageCandidate(NSString *text);
FOUNDATION_EXPORT NSDictionary *OGPluginUIServiceMessageDescription(int64_t peerId, int32_t messageId, NSString *text, bool outgoing, bool hasDocument);
FOUNDATION_EXPORT void OGPluginUIServiceMessageAction(int64_t peerId, int32_t messageId, NSString *text, bool outgoing, bool hasDocument, NSString *identifier);
FOUNDATION_EXPORT void OGPluginUIBrowserLinkAsync(NSString *url, void (^completion)(NSDictionary *outcome));

@interface OGPluginUIBridge : NSObject

+ (void)setInterestMask:(uint32_t)mask;
+ (int64_t)peerIdForConversationController:(UIViewController *)controller;
+ (NSArray *)messagesForConversationController:(UIViewController *)controller;
+ (NSArray *)visibleMessageCellsForConversationController:(UIViewController *)controller;
+ (NSArray *)inputFrameForConversationController:(UIViewController *)controller;
+ (void)applyMessageCellState:(NSDictionary *)state toCell:(UIView *)cell controller:(UIViewController *)controller;
+ (void)scrollConversationController:(UIViewController *)controller byX:(CGFloat)dx y:(CGFloat)dy animated:(bool)animated;
+ (int64_t)peerIdForProfileController:(UIViewController *)controller;
+ (void)showQRCodeForText:(NSString *)text title:(NSString *)title inController:(UIViewController *)controller;
+ (void)installOverlayView:(UIView *)view inController:(UIViewController *)controller;
+ (void)setChatListSurfaces:(NSArray *)surfaces;
+ (void)trackConversationController:(UIViewController *)controller;
+ (void)untrackConversationController:(UIViewController *)controller;
+ (void)setSynchronousMask:(uint32_t)mask changed:(uint32_t)changed;
+ (bool)validateMessageCell:(UIView *)cell controller:(UIViewController *)controller generation:(NSNumber *)generation messageId:(int32_t)messageId;
+ (bool)validateDialogCell:(UIView *)cell generation:(NSNumber *)generation;
+ (bool)validateProfileController:(UIViewController *)controller generation:(NSNumber *)generation;
+ (void)updateInputText:(NSString *)text controller:(UIViewController *)controller;
+ (NSString *)inputTextSnapshotForController:(UIViewController *)controller;
+ (void)applyHeaderSubtitle:(NSString *)subtitle controller:(UIViewController *)controller;
+ (void)openProfileForConversationController:(UIViewController *)controller;
+ (id)installFloatingScene:(id)scene identifier:(NSString *)identifier size:(float)size offsetX:(float)offsetX offsetY:(float)offsetY inController:(UIViewController *)controller;
+ (id)presentScene:(id)scene identifier:(NSString *)identifier hint:(NSString *)hint inController:(UIViewController *)controller;

@end

#endif
