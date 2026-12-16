#import "TGOnegramBubblesSettingsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGMessage.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGReplyMessageMediaAttachment.h"

#import "TGPresentation.h"
#import "TGPresentationAssets.h"
#import "TGAppearancePreviewCollectionItem.h"
#import "TGOnegramSettings.h"
#import "TGOnegramSliderCollectionItem.h"

@implementation TGOnegramBubblesSettingsController
{
    TGAppearancePreviewCollectionItem *_bubblePreviewItem;
}

static TGMessage *TGOnegramBubblePreviewMessage(int mid, int64_t fromUid, bool outgoing, NSString *text, int date)
{
    TGMessage *message = [[TGMessage alloc] init];
    message.mid = mid;
    message.fromUid = fromUid;
    message.outgoing = outgoing;
    message.text = text;
    message.date = (NSTimeInterval)(60 * date);
    message.deliveryState = TGMessageDeliveryStateDelivered;
    return message;
}

- (instancetype)init
{
    self = [super initWithTitle:TGLocalized(@"OnegramSettings.Bubbles")];
    if (self != nil)
    {
        _bubblePreviewItem = [[TGAppearancePreviewCollectionItem alloc] init];
        __weak TGOnegramBubblesSettingsController *weakSelf = self;
        _bubblePreviewItem.heightChanged = ^
        {
            TGOnegramBubblesSettingsController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf.collectionLayout invalidateLayout];
        };
        _bubblePreviewItem.messages = [self bubblePreviewMessages];
    }
    return self;
}

- (NSArray *)bubblePreviewMessages
{
    TGMessage *replyTarget = TGOnegramBubblePreviewMessage(1, 2, false, TGLocalized(@"OnegramSettings.PreviewReply"), 1099);
    TGReplyMessageMediaAttachment *replyAttachment = [[TGReplyMessageMediaAttachment alloc] init];
    replyAttachment.replyMessageId = replyTarget.mid;
    replyAttachment.replyMessage = replyTarget;

    TGMessage *incoming = TGOnegramBubblePreviewMessage(2, 1, false, TGLocalized(@"OnegramSettings.PreviewIncoming"), 1100);
    incoming.mediaAttachments = @[replyAttachment];

    TGMessage *outgoing = TGOnegramBubblePreviewMessage(3, 2, true, TGLocalized(@"OnegramSettings.PreviewOutgoing"), 1101);
    outgoing.isEdited = true;
    outgoing.editDate = outgoing.date + 60.0;
    return @[outgoing, incoming];
}

- (void)settingDidChange:(NSString *)key
{
    if ([key isEqualToString:TGOnegramSettingMessagesReplyAuthorColor] || [key isEqualToString:TGOnegramSettingMessagesEditedPencil])
        _bubblePreviewItem.messages = [self bubblePreviewMessages];
}

- (NSArray *)buildSections
{
    NSMutableArray *items = [[NSMutableArray alloc] initWithObjects:_bubblePreviewItem, nil];
    if (TGCurrentInterfaceStyle() == 0)
    {
        TGPresentationPallete *pallete = (self.presentation ?: [TGPresentation current]).pallete;
        NSInteger themeRadius = (NSInteger)lroundf((float)[TGPresentationAssets defaultChatBubbleRadius]);
        NSInteger maximumRadius = MAX((NSInteger)15, themeRadius);
        NSInteger storedRadius = [TGOnegramSettings integerForKey:TGOnegramSettingMessagesBubbleRadius];
        TGOnegramSliderCollectionItem *radiusItem = [[TGOnegramSliderCollectionItem alloc] initWithTitle:TGLocalized(@"OnegramSettings.BubbleRadius") minimumValue:0 maximumValue:maximumRadius value:storedRadius < 0 ? themeRadius : MIN(storedRadius, maximumRadius)];
        radiusItem.reversed = true;
        __weak TGOnegramBubblesSettingsController *weakSelf = self;
        radiusItem.valueFormatter = ^NSString *(NSInteger value)
        {
            return value == themeRadius ? TGLocalized(@"OnegramSettings.Default") : [[NSString alloc] initWithFormat:@"%d", (int)value];
        };
        radiusItem.valueChanged = ^(NSInteger value)
        {
            TGOnegramBubblesSettingsController *strongSelf = weakSelf;
            if (strongSelf != nil)
                strongSelf->_bubblePreviewItem.messagePresentation = [TGPresentation presentationWithPallete:pallete bubbleRadius:value == themeRadius ? -1 : value];
        };
        radiusItem.valueCommitted = ^(NSInteger value)
        {
            [TGOnegramSettings setInteger:value == themeRadius ? -1 : value forKey:TGOnegramSettingMessagesBubbleRadius];
        };
        [items addObject:radiusItem];
    }
    [items addObject:[self switchWithTitle:TGLocalized(@"OnegramSettings.ReplyAuthorColor") key:TGOnegramSettingMessagesReplyAuthorColor description:TGLocalized(@"OnegramSettings.ReplyAuthorColorInfo")]];
    [items addObject:[self switchWithTitle:TGLocalized(@"OnegramSettings.EditedPencil") key:TGOnegramSettingMessagesEditedPencil description:TGLocalized(@"OnegramSettings.EditedPencilInfo")]];

    return @[[self sectionWithHeader:nil items:items footer:TGLocalized(@"OnegramSettings.BubblesInfo")]];
}

@end
