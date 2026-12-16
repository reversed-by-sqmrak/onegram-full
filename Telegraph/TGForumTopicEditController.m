#import "TGForumTopicEditController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGBlockVariantCollectionItem.h"
#import "TGCollectionMenuSection.h"
#import "TGCollectionMenuSectionList.h"
#import "TGCollectionMenuView.h"
#import "TGCommentCollectionItem.h"
#import "TGCustomEmojiPickerController.h"
#import "TGForumTopicSignals.h"
#import "TGHeaderCollectionItem.h"
#import "TGPeerColorOption.h"
#import "TGPeerColorPickerCollectionItem.h"
#import "TGUsernameCollectionItem.h"

@interface TGForumTopicEditController ()
{
    bool _isNew;
    int32_t _iconColor;
    int64_t _iconEmojiId;
    TGUsernameCollectionItem *_titleItem;
    TGPeerColorPickerCollectionItem *_colorItem;
    TGBlockVariantCollectionItem *_iconItem;
    UIBarButtonItem *_doneItem;
    void (^_completion)(NSString *title, bool isNew, int32_t iconColor, int64_t iconEmojiId);
}

- (void)_updateIconVariant;
- (void)_pickIcon;
- (void)donePressed;

@end

@implementation TGForumTopicEditController

- (instancetype)initWithTitle:(NSString *)title iconColor:(int32_t)iconColor iconEmojiId:(int64_t)iconEmojiId isNew:(bool)isNew
{
    self = [super init];
    if (self != nil)
    {
        _isNew = isNew;
        _iconColor = iconColor;
        _iconEmojiId = iconEmojiId;

        [self setTitle:TGLocalized(isNew ? @"ForumTopic.NewTitle" : @"ForumTopic.EditTitle")];

        _doneItem = [[UIBarButtonItem alloc] initWithTitle:TGLocalized(isNew ? @"ForumTopic.Create" : @"Common.Done") style:UIBarButtonItemStyleDone target:self action:@selector(donePressed)];
        _doneItem.enabled = title.length != 0;
        [self setRightBarButtonItem:_doneItem];

        __weak TGForumTopicEditController *weakSelf = self;

        _titleItem = [[TGUsernameCollectionItem alloc] init];
        _titleItem.placeholder = TGLocalized(@"ForumTopic.TitlePlaceholder");
        _titleItem.username = title;
        _titleItem.usernameValid = true;
        _titleItem.clearable = true;
        _titleItem.autocapitalizationType = UITextAutocapitalizationTypeSentences;
        _titleItem.returnKeyType = UIReturnKeyDone;
        _titleItem.shouldChangeText = ^bool(NSString *text)
        {
            return text.length < 129;
        };
        _titleItem.usernameChanged = ^(NSString *value)
        {
            TGForumTopicEditController *strongSelf = weakSelf;
            if (strongSelf != nil)
                strongSelf->_doneItem.enabled = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length != 0;
        };
        _titleItem.returnPressed = ^(TGUsernameCollectionItem *__unused item)
        {
            TGForumTopicEditController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf donePressed];
        };

        TGCollectionMenuSection *titleSection = [[TGCollectionMenuSection alloc] initWithItems:@[[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"ForumTopic.TitleHeader")], _titleItem]];
        titleSection.insets = UIEdgeInsetsMake(32.0f, 0.0f, 0.0f, 0.0f);
        [[self menuSections] addSection:titleSection];

        NSMutableArray *iconItems = [[NSMutableArray alloc] init];
        [iconItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"ForumTopic.IconHeader")]];

        if (isNew)
        {
            NSMutableArray *options = [[NSMutableArray alloc] init];
            for (NSNumber *color in [TGForumTopicSignals iconColors])
            {
                TGPeerColorOption *option = [[TGPeerColorOption alloc] initWithColorId:color.intValue hidden:false colors:@[color] darkColors:nil channelMinLevel:0 groupMinLevel:0];
                [options addObject:option];
            }
            _colorItem = [[TGPeerColorPickerCollectionItem alloc] init];
            _colorItem.options = options;
            _colorItem.selectedColorId = iconColor;
            _colorItem.optionSelected = ^(TGPeerColorOption *option)
            {
                TGForumTopicEditController *strongSelf = weakSelf;
                if (strongSelf != nil)
                {
                    strongSelf->_iconColor = option.colorId;
                    strongSelf->_colorItem.selectedColorId = option.colorId;
                }
            };
            [iconItems addObject:_colorItem];
        }

        _iconItem = [[TGBlockVariantCollectionItem alloc] initWithTitle:TGLocalized(@"ForumTopic.Emoji") variant:@"" selected:^
        {
            TGForumTopicEditController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _pickIcon];
        }];
        [iconItems addObject:_iconItem];
        [iconItems addObject:[[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(isNew ? @"ForumTopic.IconHelpNew" : @"ForumTopic.IconHelp")]];

        TGCollectionMenuSection *iconSection = [[TGCollectionMenuSection alloc] initWithItems:iconItems];
        iconSection.insets = UIEdgeInsetsMake(22.0f, 0.0f, 32.0f, 0.0f);
        [[self menuSections] addSection:iconSection];

        [self _updateIconVariant];
    }
    return self;
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (_isNew && _titleItem.username.length == 0)
        [_titleItem becomeFirstResponder];
}

- (void)_updateIconVariant
{
    _iconItem.variant = TGLocalized(_iconEmojiId != 0 ? @"PeerAppearance.EmojiSet" : @"PeerAppearance.EmojiNone");
}

- (void)_pickIcon
{
    [[self view] endEditing:true];

    __weak TGForumTopicEditController *weakSelf = self;
    NSString *removeTitle = nil;
    if (_iconEmojiId != 0)
        removeTitle = TGLocalized(@"PeerAppearance.EmojiRemove");

    SSignal *featuredDocumentIds = [[TGForumTopicSignals defaultIconDocumentIds] catch:^SSignal *(__unused id error)
    {
        return [SSignal single:@[]];
    }];
    TGCustomEmojiPickerController *controller = [[TGCustomEmojiPickerController alloc] initWithTitle:TGLocalized(@"ForumTopic.Emoji") removeTitle:removeTitle featuredTitle:TGLocalized(@"ForumTopic.DefaultIcons") featuredDocumentIds:featuredDocumentIds];
    controller.completion = ^(int64_t documentId)
    {
        TGForumTopicEditController *strongSelf = weakSelf;
        if (strongSelf != nil)
        {
            strongSelf->_iconEmojiId = documentId;
            [strongSelf _updateIconVariant];
            [[strongSelf navigationController] popToViewController:strongSelf animated:true];
        }
    };
    [[self navigationController] pushViewController:controller animated:true];
}

- (void)donePressed
{
    NSString *title = [[_titleItem.username stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] copy];
    if (title.length != 0)
    {
        [[self view] endEditing:true];
        if (_completion != nil)
            _completion(title, _isNew, _iconColor, _iconEmojiId);
    }
}

@end
