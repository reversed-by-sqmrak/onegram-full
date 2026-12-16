#import "TGInviteLinkActions.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGCustomAlertView.h"
#import "TGShareMenu.h"
#import "TGSendMessageSignals.h"

@implementation TGInviteLinkActions

+ (void)copyLink:(NSString *)link
{
    if (link.length == 0)
        return;
    [[UIPasteboard generalPasteboard] setString:link];
    [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"GroupInfo.InviteLink.CopyAlert.Success") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
}

+ (void)shareLink:(NSString *)link fromController:(TGViewController *)controller sourceView:(UIView *)sourceView
{
    if (link.length == 0)
        return;

    __weak TGViewController *weakController = controller;
    __weak UIView *weakSourceView = sourceView;
    CGRect (^sourceRect)(void) = ^CGRect
    {
        TGViewController *strongController = weakController;
        UIView *strongSourceView = weakSourceView;
        if (strongController == nil || strongSourceView == nil)
            return CGRectZero;
        return [strongSourceView convertRect:strongSourceView.bounds toView:strongController.view];
    };

    [TGShareMenu presentInParentController:controller menuController:nil buttonTitle:TGLocalized(@"ShareMenu.CopyShareLink") buttonAction:^
    {
        [[UIPasteboard generalPasteboard] setString:link];
    } shareAction:^(NSArray *peerIds, NSString *caption)
    {
        [[TGShareSignals shareText:link toPeerIds:peerIds caption:caption] startWithNext:nil];
    } externalShareItemSignal:[SSignal single:link] sourceView:[controller view] sourceRect:sourceRect barButtonItem:nil];
}

@end
