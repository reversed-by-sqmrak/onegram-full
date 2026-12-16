#import "TGCustomEmojiPickerController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGCustomEmojiKeyboardView.h"
#import "TGCustomEmojiSignals.h"
#import "TGCustomEmojiThumbnail.h"
#import "TGPresentation.h"

@interface TGCustomEmojiKeyboardView (TGOnegramPicker)
@property (nonatomic, strong) NSString *featuredTitle;
@property (nonatomic, strong) NSArray *featuredItems;
@property (nonatomic) bool hidesHint;
@end

@implementation TGCustomEmojiPickerController
{
    NSString *_featuredTitle;
    SSignal *_featuredDocumentIds;
    SMetaDisposable *_featuredDisposable;
    TGCustomEmojiKeyboardView *_keyboardView;
    void (^_completion)(int64_t);
}

- (instancetype)initWithTitle:(NSString *)title removeTitle:(NSString *)removeTitle featuredTitle:(NSString *)featuredTitle featuredDocumentIds:(SSignal *)featuredDocumentIds
{
    self = [super init];
    if (self != nil)
    {
        [self setTitle:title];
        _featuredTitle = featuredTitle;
        _featuredDocumentIds = featuredDocumentIds;
        _featuredDisposable = [[SMetaDisposable alloc] init];
        if (removeTitle.length != 0)
            [self setRightBarButtonItem:[[UIBarButtonItem alloc] initWithTitle:removeTitle style:UIBarButtonItemStylePlain target:self action:@selector(removePressed)]];
    }
    return self;
}

- (void)dealloc
{
    [_featuredDisposable dispose];
}

- (void)loadView
{
    [super loadView];

    TGPresentation *presentation = [TGPresentation current];
    self.view.backgroundColor = presentation.pallete.backgroundColor;

    _keyboardView = [[TGCustomEmojiKeyboardView alloc] initWithFrame:self.view.bounds];
    _keyboardView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    if ([_keyboardView respondsToSelector:@selector(setHidesHint:)])
        _keyboardView.hidesHint = true;
    _keyboardView.presentation = presentation;
    if ([_keyboardView respondsToSelector:@selector(setFeaturedTitle:)])
        _keyboardView.featuredTitle = _featuredTitle;

    __weak TGCustomEmojiPickerController *weakSelf = self;
    _keyboardView.itemSelected = ^(TGCustomEmojiItem *item, __unused UIImage *image)
    {
        TGCustomEmojiPickerController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf _complete:item.documentId];
    };
    [self.view addSubview:_keyboardView];
    [self controllerInsetUpdated:UIEdgeInsetsZero];
    [_keyboardView loadIfNeeded];

    if (_featuredDocumentIds != nil)
    {
        SSignal *featuredSignal = [_featuredDocumentIds deliverOn:[SQueue mainQueue]];
        _featuredDisposable.disposable = [featuredSignal startWithNext:^(NSArray *documentIds)
        {
            TGCustomEmojiPickerController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf _loadFeatured:documentIds];
        }];
    }
}

- (void)_loadFeatured:(NSArray *)documentIds
{
    if (documentIds.count == 0)
    {
        _keyboardView.featuredItems = @[];
        return;
    }

    NSMutableDictionary *itemsByIdentifier = [[NSMutableDictionary alloc] init];
    __block NSUInteger remaining = documentIds.count;
    __weak TGCustomEmojiPickerController *weakSelf = self;
    for (NSNumber *documentIdNumber in documentIds)
    {
        int64_t documentId = documentIdNumber.longLongValue;
        TGCustomEmojiLoadThumbnail(documentId, ^(NSString *thumbnailUri)
        {
            TGCustomEmojiItem *item = [[TGCustomEmojiItem alloc] initWithDocumentId:documentId alt:nil thumbnailUri:thumbnailUri];
            itemsByIdentifier[documentIdNumber] = item;
            remaining--;
            if (remaining == 0)
            {
                TGCustomEmojiPickerController *strongSelf = weakSelf;
                if (strongSelf == nil)
                    return;
                NSMutableArray *items = [[NSMutableArray alloc] init];
                for (NSNumber *identifier in documentIds)
                {
                    TGCustomEmojiItem *resolved = itemsByIdentifier[identifier];
                    if (resolved != nil)
                        [items addObject:resolved];
                }
                if ([strongSelf->_keyboardView respondsToSelector:@selector(setFeaturedItems:)])
                    strongSelf->_keyboardView.featuredItems = items;
            }
        });
    }
}

- (void)controllerInsetUpdated:(UIEdgeInsets)previousInset
{
    [super controllerInsetUpdated:previousInset];
    _keyboardView.contentInset = self.controllerInset;
}

- (void)removePressed
{
    [self _complete:0];
}

- (void)_complete:(int64_t)documentId
{
    if (_completion != nil)
        _completion(documentId);
}

@end
