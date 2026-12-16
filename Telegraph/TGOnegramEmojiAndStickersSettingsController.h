#import "TGOnegramSettingsController.h"

@interface TGOnegramEmojiAndStickersSettingsController : TGOnegramSettingsController

- (void)dealloc;
- (instancetype)init;
- (void)animatedEmojiStoreUpdated:(NSNotification *)notification;
- (NSArray *)stickerPreviewMessages;
- (void)settingDidChange:(NSString *)key;
- (void)setEmojiRenderMode:(int)mode;
- (void)emojiStockPressed;
- (void)emojiNewPressed;
- (void)emojiCombinedPressed;
- (void)stickerPacksPressed;
- (NSArray *)buildSections;

@end
