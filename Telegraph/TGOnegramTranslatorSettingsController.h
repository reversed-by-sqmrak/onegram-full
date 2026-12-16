#import "TGOnegramSettingsController.h"

@interface TGOnegramTranslatorSettingsController : TGOnegramSettingsController

- (instancetype)init;
- (bool)rebuildsForSettingKey:(NSString *)key;
- (NSArray *)buildSections;

@end
