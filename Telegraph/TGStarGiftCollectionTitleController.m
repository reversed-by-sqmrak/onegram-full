#import "TGStarGiftCollectionTitleController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGCommentCollectionItem.h"
#import "TGHeaderCollectionItem.h"
#import "TGUsernameCollectionItem.h"

@interface TGStarGiftCollectionTitleController ()
{
    TGUsernameCollectionItem *_titleItem;
    UIBarButtonItem *_doneItem;
}
@end

@implementation TGStarGiftCollectionTitleController

- (instancetype)initWithTitle:(NSString *)title isNew:(bool)isNew
{
    self = [super init];
    if (self != nil)
    {
        self.title = TGLocalized(isNew ? @"GiftCollections.NewTitle" : @"GiftCollections.RenameTitle");
        
        _doneItem = [[UIBarButtonItem alloc] initWithTitle:TGLocalized(isNew ? @"GiftCollections.Create" : @"Common.Done") style:UIBarButtonItemStyleDone target:self action:@selector(donePressed)];
        _doneItem.enabled = title.length != 0;
        [self setRightBarButtonItem:_doneItem];
        
        _titleItem = [[TGUsernameCollectionItem alloc] init];
        _titleItem.placeholder = TGLocalized(@"GiftCollections.TitlePlaceholder");
        _titleItem.username = title;
        _titleItem.usernameValid = true;
        _titleItem.clearable = true;
        _titleItem.autocapitalizationType = UITextAutocapitalizationTypeWords;
        _titleItem.returnKeyType = UIReturnKeyDone;
        
        __weak TGStarGiftCollectionTitleController *weakSelf = self;
        _titleItem.shouldChangeText = ^bool(NSString *text)
        {
            return text.length < 13;
        };
        _titleItem.usernameChanged = ^(NSString *username)
        {
            __strong TGStarGiftCollectionTitleController *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                NSString *trimmed = [username stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                strongSelf->_doneItem.enabled = trimmed.length != 0;
            }
        };
        _titleItem.returnPressed = ^(TGUsernameCollectionItem *item)
        {
            __strong TGStarGiftCollectionTitleController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf donePressed];
        };
        
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:@[
            [[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"GiftCollections.TitleHeader")],
            _titleItem,
            [[TGCommentCollectionItem alloc] initWithFormattedText:TGLocalized(@"GiftCollections.TitleHelp")]
        ]];
        section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
        [self.menuSections addSection:section];
    }
    return self;
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    [_titleItem becomeFirstResponder];
}

- (void)donePressed
{
    NSString *title = [_titleItem.username stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (title.length != 0)
    {
        [self.view endEditing:YES];
        if (_completion)
            _completion(title);
    }
}

@end
