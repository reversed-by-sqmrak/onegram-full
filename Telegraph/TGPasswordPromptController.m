#import "TGPasswordPromptController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGCommentCollectionItem.h"
#import "TGHeaderCollectionItem.h"
#import "TGUsernameCollectionItem.h"

@interface TGPasswordPromptController ()
{
    TGUsernameCollectionItem *_passwordItem;
    UIBarButtonItem *_doneItem;
}
@end

@implementation TGPasswordPromptController

- (instancetype)initWithTitle:(NSString *)title info:(NSString *)info
{
    self = [super init];
    if (self != nil)
    {
        self.title = title;
        
        _doneItem = [[UIBarButtonItem alloc] initWithTitle:TGLocalized(@"Common.Done") style:UIBarButtonItemStyleDone target:self action:@selector(donePressed)];
        _doneItem.enabled = false;
        [self setRightBarButtonItem:_doneItem];
        
        _passwordItem = [[TGUsernameCollectionItem alloc] init];
        _passwordItem.placeholder = TGLocalized(@"PasswordPrompt.Placeholder");
        _passwordItem.secureEntry = true;
        _passwordItem.usernameValid = true;
        _passwordItem.returnKeyType = UIReturnKeyDone;
        
        __weak TGPasswordPromptController *weakSelf = self;
        _passwordItem.usernameChanged = ^(NSString *password)
        {
            __strong TGPasswordPromptController *strongSelf = weakSelf;
            if (strongSelf != nil)
                strongSelf->_doneItem.enabled = password.length != 0;
        };
        _passwordItem.returnPressed = ^(TGUsernameCollectionItem *item)
        {
            __strong TGPasswordPromptController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf donePressed];
        };
        
        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:@[
            [[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"PasswordPrompt.Header")],
            _passwordItem,
            [[TGCommentCollectionItem alloc] initWithFormattedText:info]
        ]];
        section.insets = UIEdgeInsetsMake(32.0f, 0.0f, 32.0f, 0.0f);
        [self.menuSections addSection:section];
    }
    return self;
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    [_passwordItem becomeFirstResponder];
}

- (void)donePressed
{
    NSString *password = _passwordItem.username;
    if (password.length != 0)
    {
        [self.view endEditing:YES];
        if (_completion)
            _completion(password);
    }
}

@end
