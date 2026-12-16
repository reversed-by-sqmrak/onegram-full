#import "../submodules/LegacyComponents/LegacyComponents/TGOverlayControllerWindow.h"

@interface TGVoiceChatControllerWindow : TGOverlayControllerWindow

- (instancetype)initWithManager:(id<LegacyComponentsOverlayWindowManager>)manager parentController:(TGViewController *)parentController contentController:(TGOverlayController *)contentController;

@end
