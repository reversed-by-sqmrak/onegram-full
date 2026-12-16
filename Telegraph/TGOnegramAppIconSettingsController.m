#import "TGOnegramAppIconSettingsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGOnegramAppIcons.h"
#import "TGOnegramAppIcon.h"
#import "TGOnegramAppIconCollectionItem.h"
#import "TGCustomAlertView.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"

@implementation TGOnegramAppIconSettingsController
{
    NSArray *_iconItems;
    bool _applying;
}

- (instancetype)init
{
    return [super initWithTitle:TGLocalized(@"OnegramSettings.AppIcon")];
}

- (NSArray *)buildSections
{
    TGOnegramAppIcon *currentIcon = [TGOnegramAppIcons currentIcon];
    NSMutableArray *items = [[NSMutableArray alloc] init];
    __weak TGOnegramAppIconSettingsController *weakSelf = self;
    for (TGOnegramAppIcon *icon in [TGOnegramAppIcons icons])
    {
        TGOnegramAppIconCollectionItem *item = [[TGOnegramAppIconCollectionItem alloc] initWithIcon:icon];
        if (icon.isDefault)
            [item setSubtitle:[[NSString alloc] initWithFormat:TGLocalized(@"OnegramSettings.AppIconDefaultFormat"), icon.source]];
        else
            [item setSubtitle:icon.source];
        [item setIsChecked:[icon.identifier isEqualToString:currentIcon.identifier]];
        [item setPressed:^(TGOnegramAppIconCollectionItem *sender)
        {
            TGOnegramAppIconSettingsController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf iconPressed:sender];
        }];
        [items addObject:item];
    }
    _iconItems = items;

    NSString *footer = nil;
    int switching = [TGOnegramAppIcons switching];
    if (switching == 0)
        footer = TGLocalized(@"OnegramSettings.AppIconUnavailableInfo");
    else if (switching == 2)
        footer = TGLocalized(@"OnegramSettings.AppIconRewriteInfo");

    return @[[self sectionWithHeader:nil items:_iconItems footer:footer]];
}

- (void)iconPressed:(TGOnegramAppIconCollectionItem *)item
{
    if (_applying || item.isChecked)
        return;

    int switching = [TGOnegramAppIcons switching];
    if (switching == 0)
    {
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"OnegramSettings.AppIconUnavailableInfo") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
        return;
    }

    TGProgressWindow *progressWindow = nil;
    _applying = true;
    if (switching == 2)
    {
        progressWindow = [[TGProgressWindow alloc] init];
        [progressWindow showWithDelay:0.1];
    }

    __weak TGOnegramAppIconSettingsController *weakSelf = self;
    [TGOnegramAppIcons selectIcon:item.icon completion:^(bool success)
    {
        [progressWindow dismiss:true];
        TGOnegramAppIconSettingsController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        strongSelf->_applying = false;
        if (!success)
        {
            [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"OnegramSettings.AppIconFailed") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
            return;
        }
        for (TGOnegramAppIconCollectionItem *iconItem in strongSelf->_iconItems)
            [iconItem setIsChecked:iconItem == item];
        if (switching != 2)
            return;
        if (![TGOnegramAppIcons canRestartHomeScreen])
        {
            [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"OnegramSettings.AppIconRebootInfo") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
            return;
        }
        [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"OnegramSettings.AppIconRestartInfo") cancelButtonTitle:TGLocalized(@"OnegramSettings.AppIconRestartLater") okButtonTitle:TGLocalized(@"OnegramSettings.AppIconRestartNow") completionBlock:^(bool okButtonPressed)
        {
            if (okButtonPressed)
                [TGOnegramAppIcons restartHomeScreen];
        }];
    }];
}

@end
