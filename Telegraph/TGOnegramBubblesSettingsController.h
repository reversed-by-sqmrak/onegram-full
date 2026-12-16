#import "TGOnegramSettingsController.h"

@interface TGOnegramBubblesSettingsController : TGOnegramSettingsController

- (instancetype)init;
- (NSArray *)bubblePreviewMessages;
- (void)settingDidChange:(NSString *)key;
- (NSArray *)buildSections;

@end
