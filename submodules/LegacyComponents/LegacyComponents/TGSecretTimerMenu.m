#import "TGSecretTimerMenu.h"

#import "LegacyComponentsInternal.h"

#import "TGStringUtils.h"
#import "TGMenuSheetController.h"

#import "TGMenuSheetTitleItemView.h"
#import "TGMenuSheetButtonItemView.h"
#import "TGSecretTimerPickerItemView.h"

@implementation TGSecretTimerMenu

+ (TGMenuSheetController *)presentInParentController:(TGViewController *)parentController context:(id<LegacyComponentsContext>)context dark:(bool)dark description:(NSString *)description values:(NSArray *)values value:(NSNumber *)value completed:(void (^)(NSNumber *))completed dismissed:(void (^)(void))dismissed sourceView:(UIView *)sourceView sourceRect:(CGRect (^)(void))sourceRect
{
    TGMenuSheetController *controller = [[TGMenuSheetController alloc] initWithContext:context dark:dark];
    controller.dismissesByOutsideTap = true;
    controller.hasSwipeGesture = true;
    controller.narrowInLandscape = true;
    controller.sourceRect = sourceRect;
    controller.permittedArrowDirections = (UIPopoverArrowDirectionUp | UIPopoverArrowDirectionDown);
    controller.willDismiss = ^(__unused bool manual)
    {
        if (dismissed != nil)
            dismissed();
    };
    
    NSMutableArray *itemViews = [[NSMutableArray alloc] init];
    if (description.length > 0)
    {
        TGMenuSheetTitleItemView *titleItem = [[TGMenuSheetTitleItemView alloc] initWithTitle:nil subtitle:description];
        [itemViews addObject:titleItem];
    }
    
    TGSecretTimerPickerItemView *timerItem = [[TGSecretTimerPickerItemView alloc] initWithValues:values value:value];
    [itemViews addObject:timerItem];
    
    __weak TGMenuSheetController *weakController = controller;
    __weak TGSecretTimerPickerItemView *weakTimerItem = timerItem;
    TGMenuSheetButtonItemView *doneItem = [[TGMenuSheetButtonItemView alloc] initWithTitle:TGLocalized(@"Common.Done") type:TGMenuSheetButtonTypeSend action:^
    {
        __strong TGSecretTimerPickerItemView *strongTimerItem = weakTimerItem;
        if (strongTimerItem != nil)
        {
            NSNumber *value = strongTimerItem.value;
            completed(value);
        }
        
        __strong TGMenuSheetController *strongController = weakController;
        [strongController dismissAnimated:true];
    }];
    [itemViews addObject:doneItem];
    
    [controller setItemViews:itemViews animated:false];
    [controller presentInViewController:(UIViewController *)parentController sourceView:sourceView animated:true];
    
    return controller;
}

+ (TGMenuSheetController *)presentMediaTimerInParentController:(TGViewController *)parentController context:(id<LegacyComponentsContext>)context dark:(bool)dark description:(NSString *)description value:(NSNumber *)value completed:(void (^)(NSNumber *))completed dismissed:(void (^)(void))dismissed sourceView:(UIView *)sourceView sourceRect:(CGRect (^)(void))sourceRect
{
    TGMenuSheetController *controller = [[TGMenuSheetController alloc] initWithContext:context dark:dark];
    controller.dismissesByOutsideTap = true;
    controller.hasSwipeGesture = true;
    controller.narrowInLandscape = true;
    controller.sourceRect = sourceRect;
    controller.permittedArrowDirections = (UIPopoverArrowDirectionUp | UIPopoverArrowDirectionDown);
    controller.willDismiss = ^(__unused bool manual)
    {
        if (dismissed != nil)
            dismissed();
    };

    NSMutableArray *itemViews = [[NSMutableArray alloc] init];
    if (description.length != 0)
        [itemViews addObject:[[TGMenuSheetTitleItemView alloc] initWithTitle:nil subtitle:description]];

    __weak TGMenuSheetController *weakController = controller;
    int32_t currentValue = value.intValue;
    NSArray *timerValues = @[@(INT_MAX), @(3), @(10), @(30), @(0)];
    for (NSNumber *timerValue in timerValues)
    {
        int32_t seconds = timerValue.intValue;
        NSString *title = nil;
        if (seconds == 0)
            title = TGLocalized(@"MediaPicker.Timer.DoNotDelete");
        else if (seconds == INT_MAX)
            title = TGLocalized(@"MediaPicker.Timer.ViewOnce");
        else
            title = [TGStringUtils stringForMessageTimerSeconds:(NSUInteger)seconds];

        TGMenuSheetButtonType type = seconds == currentValue ? TGMenuSheetButtonTypeSend : TGMenuSheetButtonTypeDefault;
        [itemViews addObject:[[TGMenuSheetButtonItemView alloc] initWithTitle:title type:type action:^
        {
            if (completed != nil)
            {
                if (seconds == 0)
                    completed(nil);
                else
                    completed(@(seconds));
            }
            __strong TGMenuSheetController *strongController = weakController;
            [strongController dismissAnimated:true];
        }]];
    }

    [itemViews addObject:[[TGMenuSheetButtonItemView alloc] initWithTitle:TGLocalized(@"Common.Cancel") type:TGMenuSheetButtonTypeCancel action:^
    {
        __strong TGMenuSheetController *strongController = weakController;
        [strongController dismissAnimated:true];
    }]];

    [controller setItemViews:itemViews animated:false];
    [controller presentInViewController:parentController sourceView:sourceView animated:true];

    return controller;
}

+ (NSArray *)secretMediaTimerValues
{
    NSMutableArray *timerValues = [[NSMutableArray alloc] init];
    for (int i = 0; i < 20; i++)
    {
        [timerValues addObject:@(i)];
    }
    for (int i = 20; i <= 60; i += 5)
    {
        [timerValues addObject:@(i)];
    }
    return timerValues;
}

@end
