#import "TGOnegramAvatarsSettingsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGLetteredAvatarView.h"

#import "TGPresentation.h"
#import "TGOnegramAvatarPreviewCollectionItem.h"
#import "TGOnegramSettings.h"
#import "TGOnegramSliderCollectionItem.h"

@implementation TGOnegramAvatarsSettingsController

- (instancetype)init
{
    return [super initWithTitle:TGLocalized(@"OnegramSettings.Avatars")];
}

- (NSArray *)buildSections
{
    NSMutableArray *sections = [[NSMutableArray alloc] init];
    if (TGCurrentInterfaceStyle() != 0)
    {
        TGOnegramAvatarPreviewCollectionItem *previewItem = [[TGOnegramAvatarPreviewCollectionItem alloc] init];
        TGOnegramSliderCollectionItem *roundnessItem = [self sliderWithTitle:TGLocalized(@"OnegramSettings.AvatarRoundness") key:TGOnegramSettingAppearanceAvatarRoundness minimumValue:-1 maximumValue:100 formatter:^NSString *(NSInteger value)
        {
            return value < 0 ? TGLocalized(@"OnegramSettings.Default") : [[NSString alloc] initWithFormat:@"%d%%", (int)value];
        }];
        __weak TGOnegramAvatarPreviewCollectionItem *weakPreviewItem = previewItem;
        roundnessItem.valueChanged = ^(NSInteger value)
        {
            [TGLetteredAvatarView setCornerRoundness:value < 0 ? -1.0f : (CGFloat)value / 100.0f];
            [weakPreviewItem refresh];
        };
        [sections addObject:[self sectionWithHeader:nil items:@[previewItem, roundnessItem] footer:TGLocalized(@"OnegramSettings.AvatarsInfo")]];
    }
    if (![TGPresentation brandedIOS6Style])
    {
        [sections addObject:[self sectionWithHeader:nil items:@[
            [self switchWithTitle:TGLocalized(@"OnegramAppearance.RoundChatAvatar") key:TGOnegramSettingAppearanceRoundChatAvatar]
        ] footer:nil]];
    }
    return sections;
}

@end
