#import "TGVoiceChatControllerWindow.h"

@implementation TGVoiceChatControllerWindow

- (instancetype)initWithManager:(id<LegacyComponentsOverlayWindowManager>)manager parentController:(TGViewController *)parentController contentController:(TGOverlayController *)contentController
{
    self = [super initWithManager:manager parentController:parentController contentController:contentController];
    if (self != nil)
        self.windowLevel = UIWindowLevelStatusBar - 1.0f;
    return self;
}

@end
