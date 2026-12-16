#import "TGOnegramEmojiAndStickersSettingsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGMessage.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDocumentMediaAttachment.h"

#import "TGAnimatedEmojiStore.h"
#import "TGAppearancePreviewCollectionItem.h"
#import "TGCheckCollectionItem.h"
#import "TGPresentation.h"
#import "TGOnegramSettings.h"
#import "TGOnegramSliderCollectionItem.h"
#import "TGStickerPacksSettingsController.h"

@implementation TGOnegramEmojiAndStickersSettingsController
{
    TGAppearancePreviewCollectionItem *_stickerPreviewItem;
    TGDocumentMediaAttachment *_previewSticker;
}

static TGMessage *TGOnegramStickerPreviewMessage(int mid, int64_t fromUid, bool outgoing, NSString *text, int date)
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

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self name:TGAnimatedEmojiStoreDidUpdateNotification object:nil];
}

- (instancetype)init
{
    self = [super initWithTitle:TGLocalized(@"OnegramSettings.EmojiAndStickers")];
    if (self != nil)
    {
        NSString *stickerPath = [[NSBundle mainBundle] pathForResource:@"OnegramPreviewSticker" ofType:@"tgs"];
        TGDocumentMediaAttachment *previewSticker = nil;
        if (stickerPath.length != 0)
        {
            previewSticker = [[TGDocumentMediaAttachment alloc] init];
            previewSticker.localDocumentId = 1735552257LL;
            previewSticker.mimeType = @"application/x-tgsticker";
            NSURL *stickerURL = [NSURL fileURLWithPath:stickerPath];
            previewSticker.documentUri = [stickerURL absoluteString];
            previewSticker.attributes = @[
                [[TGDocumentAttributeFilename alloc] initWithFilename:@"OnegramPreviewSticker.tgs"],
                [[TGDocumentAttributeImageSize alloc] initWithSize:CGSizeMake(256.0f, 256.0f)],
                [[TGDocumentAttributeSticker alloc] initWithAlt:@"👋" packReference:nil mask:nil]
            ];
        }
        _previewSticker = previewSticker;

        _stickerPreviewItem = [[TGAppearancePreviewCollectionItem alloc] init];
        __weak TGOnegramEmojiAndStickersSettingsController *weakSelf = self;
        _stickerPreviewItem.heightChanged = ^
        {
            TGOnegramEmojiAndStickersSettingsController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf.collectionLayout invalidateLayout];
        };
        _stickerPreviewItem.messages = [self stickerPreviewMessages];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(animatedEmojiStoreUpdated:) name:TGAnimatedEmojiStoreDidUpdateNotification object:nil];
    }
    return self;
}

- (void)animatedEmojiStoreUpdated:(NSNotification *)__unused notification
{
    if ([TGOnegramSettings boolForKey:TGOnegramSettingMessagesAnimatedEmoji])
        _stickerPreviewItem.messages = [self stickerPreviewMessages];
}

- (NSArray *)stickerPreviewMessages
{
    TGMessage *first = TGOnegramStickerPreviewMessage(4, 1, false, @"👍", 1101);
    if (_previewSticker != nil)
    {
        TGMessage *second = TGOnegramStickerPreviewMessage(5, 2, true, @"", 1102);
        second.mediaAttachments = @[_previewSticker];
        return @[second, first];
    }
    return @[first];
}

- (void)settingDidChange:(NSString *)key
{
    if ([key isEqualToString:TGOnegramSettingMessagesStickerScale])
    {
        _stickerPreviewItem.stickerScale = 0.0f;
    }
    else if ([key isEqualToString:TGOnegramSettingMessagesHideStickerTime] || [key isEqualToString:TGOnegramSettingMessagesAnimatedEmoji] || [key isEqualToString:TGOnegramSettingMessagesAnimatedStickers])
    {
        _stickerPreviewItem.messages = [self stickerPreviewMessages];
    }
}

- (void)setEmojiRenderMode:(int)mode
{
    if ((int)TGCurrentEmojiRenderMode() == mode)
        return;
    TGSetEmojiRenderMode((TGEmojiRenderMode)mode);
    [_stickerPreviewItem refreshMetrics];
    [self rebuild];
}

- (void)emojiStockPressed
{
    [self setEmojiRenderMode:TGEmojiRenderModeStockOnly];
}

- (void)emojiNewPressed
{
    [self setEmojiRenderMode:TGEmojiRenderModeNewOnly];
}

- (void)emojiCombinedPressed
{
    [self setEmojiRenderMode:TGEmojiRenderModeCombined];
}

- (void)stickerPacksPressed
{
    TGStickerPacksSettingsController *controller = [[TGStickerPacksSettingsController alloc] initWithEditing:false masksMode:false];
    [self.navigationController pushViewController:controller animated:true];
}

- (NSArray *)buildSections
{
    __weak TGOnegramEmojiAndStickersSettingsController *weakSelf = self;
    TGEmojiRenderMode mode = TGCurrentEmojiRenderMode();

    TGCheckCollectionItem *stockItem = [[TGCheckCollectionItem alloc] initWithTitle:TGLocalized(@"Appearance.EmojiStockOnly") action:@selector(emojiStockPressed)];
    stockItem.isChecked = mode == TGEmojiRenderModeStockOnly;
    TGCheckCollectionItem *newItem = [[TGCheckCollectionItem alloc] initWithTitle:TGLocalized(@"Appearance.EmojiNewOnly") action:@selector(emojiNewPressed)];
    newItem.isChecked = mode == TGEmojiRenderModeNewOnly;
    TGCheckCollectionItem *combinedItem = [[TGCheckCollectionItem alloc] initWithTitle:TGLocalized(@"Appearance.EmojiCombined") action:@selector(emojiCombinedPressed)];
    combinedItem.isChecked = mode == TGEmojiRenderModeCombined;

    NSMutableArray *stickerItems = [[NSMutableArray alloc] init];
    [stickerItems addObject:_stickerPreviewItem];
    TGOnegramSliderCollectionItem *scaleItem = [self sliderWithTitle:TGLocalized(@"OnegramSettings.StickerSize") key:TGOnegramSettingMessagesStickerScale minimumValue:50 maximumValue:130 formatter:^NSString *(NSInteger value)
    {
        return [[NSString alloc] initWithFormat:@"%d%%", (int)value];
    }];
    scaleItem.step = 5;
    scaleItem.valueChanged = ^(NSInteger value)
    {
        TGOnegramEmojiAndStickersSettingsController *strongSelf = weakSelf;
        if (strongSelf != nil)
            strongSelf->_stickerPreviewItem.stickerScale = (CGFloat)value / 100.0f;
    };
    [stickerItems addObject:scaleItem];
    if (![TGPresentation brandedIOS6Style])
        [stickerItems addObject:[self switchWithTitle:TGLocalized(@"OnegramSettings.HideStickerTime") key:TGOnegramSettingMessagesHideStickerTime description:TGLocalized(@"OnegramSettings.HideStickerTimeInfo")]];
    [stickerItems addObject:[self switchWithTitle:TGLocalized(@"OnegramSettings.AnimatedStickers") key:TGOnegramSettingMessagesAnimatedStickers description:TGLocalized(@"OnegramSettings.AnimatedStickersInfo")]];
    [stickerItems addObject:[self switchWithTitle:TGLocalized(@"OnegramSettings.AnimatedEmoji") key:TGOnegramSettingMessagesAnimatedEmoji description:TGLocalized(@"OnegramSettings.AnimatedEmojiInfo")]];

    TGCollectionMenuSection *emojiSection = [self sectionWithHeader:TGLocalized(@"Appearance.Emoji") items:@[stockItem, newItem, combinedItem] footer:nil];
    TGCollectionMenuSection *stickerSection = [self sectionWithHeader:TGLocalized(@"OnegramSettings.Stickers") items:stickerItems footer:TGLocalized(@"OnegramSettings.StickersInfo")];
    TGCollectionMenuSection *packsSection = [self sectionWithHeader:nil items:@[
        [self actionWithTitle:TGLocalized(@"OnegramSettings.StickerPacks") variant:nil pressed:^
        {
            TGOnegramEmojiAndStickersSettingsController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf stickerPacksPressed];
        }]
    ] footer:nil];

    return @[emojiSection, stickerSection, packsSection];
}

@end
