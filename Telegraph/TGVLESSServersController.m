#import "TGVLESSServersController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGPresentation.h"
#import "TGTelegramNetworking.h"
#import "TGCollectionItem.h"
#import "TGEditableCollectionItemView.h"
#import "TGHeaderCollectionItem.h"
#import "TGCheckCollectionItem.h"
#import "TGButtonCollectionItem.h"
#import "TGCommentCollectionItem.h"

#import "../OnegramCore/VLESSConfig.h"
#import "../OnegramCore/VLESSSubscriptions.h"
#import "../OnegramCore/VLESSLatency.h"
#import "../OnegramCore/VLESSCertificateTrust.h"
#import "../OnegramCore/AWGPremium.h"
#import "../OnegramCore/AWGBundleFrames.h"
#import "../OnegramPlugins/OGPlatformQRCodeDetector.h"
#import "../OnegramPlugins/OGPlatformQRCodeDetection.h"
#import "TGActionSheet.h"
#import "TGCustomActionSheet.h"
#import "TGAccessChecker.h"
#import "TGQRCodeScanController.h"
#import "TGVLESSSubscriptionCollectionItem.h"
#import "TGVLESSPremiumCountriesController.h"

static NSString *TGVLESSQRCodeFromImage(UIImage *image)
{
#if OG_PLUGINS_AVAILABLE
    if (image == nil || image.CGImage == NULL)
        return nil;
    CGSize size = image.size;
    if (size.width <= 0.0f || size.height <= 0.0f)
        return nil;
    CGFloat scale = MIN(1.0f, 1024.0f / MAX(size.width, size.height));
    int width = MAX(1, (int)(size.width * scale));
    int height = MAX(1, (int)(size.height * scale));
    unsigned char *pixels = (unsigned char *)calloc((size_t)width * (size_t)height, 1);
    if (pixels == NULL)
        return nil;
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceGray();
    CGContextRef context = CGBitmapContextCreate(pixels, (size_t)width, (size_t)height, 8,
        (size_t)width, colorSpace, kCGImageAlphaNone);
    CGColorSpaceRelease(colorSpace);
    if (context == NULL)
    {
        free(pixels);
        return nil;
    }
    CGContextSetInterpolationQuality(context, kCGInterpolationLow);
    CGContextDrawImage(context, CGRectMake(0.0f, 0.0f, width, height), image.CGImage);
    CGContextRelease(context);
    OGPlatformQRCodeDetector *detector = [[OGPlatformQRCodeDetector alloc] init];
    NSArray *detections = [detector detectInGrayscalePixels:pixels width:width height:height
                                              bytesPerRow:(size_t)width];
    free(pixels);
    for (OGPlatformQRCodeDetection *detection in detections)
    {
        if (detection.payload.length != 0)
            return detection.payload;
    }
    return nil;
#else
    (void)image;
    return nil;
#endif
}

static const CGFloat TGVLESSEntryRowHeight = 58.0f;
static const CGFloat TGVLESSEntryCheckInset = 44.0f;
static const CGFloat TGVLESSEntryPlainInset = 15.0f;

@interface TGVLESSEntryCollectionItemView : TGEditableCollectionItemView
{
    UILabel *_titleLabel;
    UILabel *_subtitleLabel;
    UILabel *_latencyLabel;
    UIImageView *_checkView;
    UIImageView *_flagView;
    UIColor *_latencyColor;
    bool _checkable;
    bool _subtitleIsError;
}

@property (nonatomic, copy) void (^removeRequested)(void);

- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle subtitleIsError:(bool)subtitleIsError;
- (void)setCheckable:(bool)checkable checked:(bool)checked;
- (void)setFlag:(UIImage *)flag;
- (void)updateColors;
- (void)setLatencyText:(NSString *)text color:(UIColor *)color;

@end

@implementation TGVLESSEntryCollectionItemView

- (id)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.font = TGSystemFontOfSize(17.0f);
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.editingContentView addSubview:_titleLabel];

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.backgroundColor = [UIColor clearColor];
        _subtitleLabel.font = TGSystemFontOfSize(13.0f);
        _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.editingContentView addSubview:_subtitleLabel];

        _checkView = [[UIImageView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 14.0f, 11.0f)];
        [self.editingContentView addSubview:_checkView];

        _latencyLabel = [[UILabel alloc] init];
        _latencyLabel.backgroundColor = [UIColor clearColor];
        _latencyLabel.font = TGSystemFontOfSize(13.0f);
        _latencyLabel.textAlignment = NSTextAlignmentRight;
        _latencyLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self.editingContentView addSubview:_latencyLabel];

        _flagView = [[UIImageView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 14.0f, 14.0f)];
        _flagView.hidden = true;
        [self.editingContentView addSubview:_flagView];
    }
    return self;
}

- (void)setPresentation:(TGPresentation *)presentation
{
    [super setPresentation:presentation];

    _checkView.image = presentation.images.collectionMenuCheckImage;
    [self updateColors];
}

- (void)updateSubtitleColor
{
    _subtitleLabel.textColor = _subtitleIsError ? self.presentation.pallete.collectionMenuDestructiveColor : self.presentation.pallete.collectionMenuVariantColor;
}

- (void)updateColors
{
    _titleLabel.textColor = self.presentation.pallete.collectionMenuTextColor;
    [self updateSubtitleColor];
    _latencyLabel.textColor = _latencyColor != nil ? _latencyColor : self.presentation.pallete.collectionMenuVariantColor;
    _latencyLabel.hidden = _latencyLabel.text.length == 0;
}

- (void)setFlag:(UIImage *)flag
{
    _flagView.image = flag;
    _flagView.hidden = flag == nil;
}

- (void)setLatencyText:(NSString *)text color:(UIColor *)color
{
    if (_latencyLabel.text == text && _latencyColor == color)
        return;
    _latencyLabel.text = text;
    _latencyColor = color;
    [self updateColors];
    [self setNeedsLayout];
}

- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle subtitleIsError:(bool)subtitleIsError
{
    _titleLabel.text = title;
    _subtitleLabel.text = subtitle;
    _subtitleIsError = subtitleIsError;
    [self updateSubtitleColor];
    [self setNeedsLayout];
}

- (void)setCheckable:(bool)checkable checked:(bool)checked
{
    _checkable = checkable;
    _checkView.hidden = !checkable || !checked;
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 70000
    self.separatorInset = checkable ? TGVLESSEntryCheckInset : TGVLESSEntryPlainInset;
#endif
    [self setNeedsLayout];
}

- (void)deleteAction
{
    [super deleteAction];

    if (_removeRequested != nil)
        _removeRequested();
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGFloat classicInset = [TGPresentation classicThemeStyle] ? 10.0f : 0.0f;
    CGFloat editingInset = self.enableEditing && self.showsDeleteIndicator ? 38.0f : 0.0f;
    CGFloat leftInset = (_checkable ? TGVLESSEntryCheckInset : TGVLESSEntryPlainInset) + classicInset + editingInset + self.safeAreaInset.left;
    CGFloat width = MAX(0.0f, self.editingContentView.frame.size.width - leftInset - TGVLESSEntryPlainInset - classicInset - self.safeAreaInset.right);

    _titleLabel.frame = CGRectMake(leftInset, 9.0f, MAX(0.0f, width - 68.0f), 22.0f);
    _subtitleLabel.frame = CGRectMake(leftInset, 32.0f, MAX(0.0f, width - 68.0f), 17.0f);
    _latencyLabel.frame = CGRectMake(leftInset + MAX(0.0f, width - 64.0f), 32.0f, 64.0f, 17.0f);

    CGSize checkSize = _checkView.frame.size;
    _checkView.frame = CGRectMake(TGVLESSEntryPlainInset + classicInset + editingInset + self.safeAreaInset.left, CGFloor((self.editingContentView.frame.size.height - checkSize.height) / 2.0f), checkSize.width, checkSize.height);
}

@end

@interface TGVLESSEntryCollectionItem : TGCollectionItem

@property (nonatomic, strong) NSString *title;
@property (nonatomic, strong) NSString *subtitle;
@property (nonatomic) bool subtitleIsError;
@property (nonatomic) bool checkable;
@property (nonatomic) bool checked;
@property (nonatomic, strong) NSString *line;
@property (nonatomic) bool testable;
@property (nonatomic, strong) NSString *failure;
@property (nonatomic, strong) NSString *tags;
@property (nonatomic, strong) NSString *latencyText;
@property (nonatomic, strong) UIColor *latencyColor;
@property (nonatomic, copy) void (^pressed)(void);
@property (nonatomic, copy) void (^removeRequested)(void);

- (void)setLatencyText:(NSString *)text color:(UIColor *)color;

@end

@implementation TGVLESSEntryCollectionItem

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        self.deselectAutomatically = true;
        self.selectable = false;
        self.highlightable = false;
    }
    return self;
}

- (Class)itemViewClass
{
    return [TGVLESSEntryCollectionItemView class];
}

- (CGSize)itemSizeForContainerSize:(CGSize)containerSize
{
    return CGSizeMake(containerSize.width, TGVLESSEntryRowHeight);
}

- (void)setPressed:(void (^)(void))pressed
{
    _pressed = [pressed copy];
    self.selectable = _pressed != nil;
    self.highlightable = _pressed != nil;
}

- (void)itemSelected:(id)__unused actionTarget
{
    if (_pressed != nil)
        _pressed();
}

- (void)bindView:(TGCollectionItemView *)view
{
    [super bindView:view];

    TGVLESSEntryCollectionItemView *entryView = (TGVLESSEntryCollectionItemView *)view;
    [entryView setTitle:_title subtitle:_subtitle subtitleIsError:_subtitleIsError];
    [entryView setCheckable:_checkable checked:_checked];
    [entryView setLatencyText:_latencyText color:_latencyColor];
    entryView.enableEditing = _removeRequested != nil;
    __weak TGVLESSEntryCollectionItem *weakSelf = self;
    entryView.removeRequested = ^
    {
        __strong TGVLESSEntryCollectionItem *strongSelf = weakSelf;
        if (strongSelf != nil && strongSelf->_removeRequested != nil)
            strongSelf->_removeRequested();
    };
}

- (void)unbindView
{
    ((TGVLESSEntryCollectionItemView *)self.boundView).removeRequested = nil;
    [super unbindView];
}

- (void)setLatencyText:(NSString *)text color:(UIColor *)color
{
    if (_latencyText == text && (_latencyColor == color || [_latencyColor isEqual:color]))
        return;
    _latencyText = text;
    _latencyColor = color;
    TGVLESSEntryCollectionItemView *view = (TGVLESSEntryCollectionItemView *)self.boundView;
    [view setLatencyText:_latencyText color:_latencyColor];
}

@end

@interface TGVLESSImportController : TGViewController <UITextViewDelegate>
{
    UITextView *_textView;
    UILabel *_hintLabel;
    UIBarButtonItem *_saveItem;
    bool _subscription;
}

@property (nonatomic, copy) void (^saved)(void);

- (instancetype)initForSubscription:(bool)subscription;
- (void)textViewDidChange:(UITextView *)textView;
- (float)textContentHeightForWidth:(float)width;

@end

@implementation TGVLESSImportController

- (instancetype)initForSubscription:(bool)subscription
{
    self = [super init];
    if (self != nil)
    {
        _subscription = subscription;
        [self setTitleText:TGLocalized(subscription ? @"VLESS.AddSubscription" : @"VLESS.AddServers")];
        _saveItem = [[UIBarButtonItem alloc] initWithTitle:TGLocalized(@"Common.Save") style:UIBarButtonItemStyleDone target:self action:@selector(savePressed)];
        [self setRightBarButtonItem:_saveItem];
    }
    return self;
}

- (void)loadView
{
    [super loadView];

    TGPresentationPallete *pallete = TGPresentation.current.pallete;
    self.view.backgroundColor = pallete.backgroundColor;

    _hintLabel = [[UILabel alloc] init];
    _hintLabel.backgroundColor = [UIColor clearColor];
    _hintLabel.font = TGSystemFontOfSize(14.0f);
    _hintLabel.textColor = pallete.secondaryTextColor;
    _hintLabel.numberOfLines = 0;
    _hintLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _hintLabel.text = TGLocalized(_subscription ? @"VLESS.SubscriptionHint" : @"VLESS.ServersHint");
    [self.view addSubview:_hintLabel];

    _textView = [[UITextView alloc] init];
    _textView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _textView.backgroundColor = pallete.backgroundColor;
    _textView.textColor = pallete.textColor;
    _textView.font = TGSystemFontOfSize(16.0f);
    _textView.autocorrectionType = UITextAutocorrectionTypeNo;
    _textView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _textView.keyboardType = _subscription ? UIKeyboardTypeURL : UIKeyboardTypeDefault;
    _textView.delegate = self;
    [self.view addSubview:_textView];

    if (![self _updateControllerInset:false])
        [self controllerInsetUpdated:UIEdgeInsetsZero];
}

- (void)controllerInsetUpdated:(UIEdgeInsets)previousInset
{
    [super controllerInsetUpdated:previousInset];
    [self layoutContent];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self layoutContent];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    [_textView becomeFirstResponder];
}

- (void)layoutContent
{
    if (![self isViewLoaded])
        return;

    CGSize size = self.view.bounds.size;
    UIEdgeInsets inset = self.controllerInset;
    CGFloat hintWidth = MAX(0.0f, size.width - 30.0f);
    CGFloat hintHeight = CGCeil([_hintLabel.text sizeWithFont:_hintLabel.font constrainedToSize:CGSizeMake(hintWidth, 1000.0f) lineBreakMode:NSLineBreakByWordWrapping].height);
    _hintLabel.frame = CGRectMake(15.0f, inset.top + 10.0f, hintWidth, hintHeight);
    CGFloat textTop = CGRectGetMaxY(_hintLabel.frame) + 6.0f;
    _textView.frame = CGRectMake(0.0f, textTop, size.width, MAX(0.0f, size.height - inset.bottom - textTop));
}

- (void)setSaving:(bool)saving
{
    _saveItem.enabled = !saving;
    _textView.editable = !saving;
}

- (void)textViewDidChange:(UITextView *)__unused textView
{
    [self layoutContent];
}

- (float)textContentHeightForWidth:(float)width
{
    if (_textView == nil)
        return 0.0f;
    if (iosMajorVersion() < 7)
        return ceilf((float)_textView.contentSize.height);
    return ceilf((float)[_textView sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height);
}

- (void)savePressed
{
    NSString *text = [_textView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0)
        return;

    [self setSaving:true];
    [_textView resignFirstResponder];
    bool subscription = _subscription;
    __weak TGVLESSImportController *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        NSString *error = nil;
        VLESSSubscriptions *store = [VLESSSubscriptions shared];
        bool success = subscription ? [store addURL:text error:&error] != nil : [store addText:text error:&error];
        dispatch_async(dispatch_get_main_queue(), ^
        {
            __strong TGVLESSImportController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;

            [strongSelf setSaving:false];
            if (success)
            {
                if (strongSelf->_saved != nil)
                    strongSelf->_saved();
                [strongSelf.navigationController popViewControllerAnimated:true];
            }
            else
            {
                [[[UIAlertView alloc] initWithTitle:nil message:error delegate:nil cancelButtonTitle:TGLocalized(@"Common.OK") otherButtonTitles:nil] show];
            }
        });
    });
}

@end

@interface TGVLESSServersController () <UIImagePickerControllerDelegate, UINavigationControllerDelegate>
{
    TGCheckCollectionItem *_automaticItem;
    TGButtonCollectionItem *_addServersItem;
    TGCollectionMenuSection *_serversSection;

    TGButtonCollectionItem *_addSubscriptionItem;
    TGButtonCollectionItem *_refreshItem;
    TGCollectionMenuSection *_subscriptionsSection;

    NSMutableArray *_serverItems;
    NSTimer *_updateTimer;
    UIImagePickerController *_imagePicker;
    bool _refreshing;
}

- (void)updateTimerFired;
- (void)updateAutomatically;
- (void)testServers;
- (void)subscriptionsInfoChanged:(NSNotification *)notification;
- (void)latencyChanged:(NSNotification *)notification;
- (TGVLESSSubscriptionCollectionItem *)cardForSubscription:(NSDictionary *)subscription;
- (void)applyExpiry:(long long)expire toCard:(TGVLESSSubscriptionCollectionItem *)card;
- (TGVLESSSubscriptionCollectionItem *)cardForPremium:(NSDictionary *)premium;
- (void)performPremium:(BOOL (^)(NSString **error))work;
- (void)presentCountriesForPremium:(NSDictionary *)premium;
- (void)presentMoreForPremium;
- (void)applyLatencyToItem:(TGVLESSEntryCollectionItem *)item;
- (void)presentChangedCertificateForLine:(NSString *)line config:(VLESSConfig *)config;
- (NSUInteger)indexOfSubscriptionURL:(NSString *)url;
- (void)removeSubscriptionURL:(NSString *)url;
- (void)presentMoreForSubscription:(NSDictionary *)subscription;
- (void)importPayload:(NSString *)text;
- (void)pastePressed;
- (void)scanPressed;
- (void)scanWithCamera;
- (void)presentImagePickerWithSourceType:(UIImagePickerControllerSourceType)sourceType;

@end

@implementation TGVLESSServersController

- (instancetype)init
{
    return [self initModal:false];
}

- (instancetype)initModal:(bool)modal
{
    self = [super init];
    if (self != nil)
    {
        [self setTitleText:TGLocalized(@"VLESS.Title")];
        if (modal)
            [self setLeftBarButtonItem:[[UIBarButtonItem alloc] initWithTitle:TGLocalized(@"Common.Done") style:UIBarButtonItemStyleDone target:self action:@selector(donePressed)]];

        _automaticItem = [[TGCheckCollectionItem alloc] initWithTitle:TGLocalized(@"OnegramCore.VLESSAutomatic") action:@selector(automaticPressed)];
        _automaticItem.deselectAutomatically = true;
        _addServersItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"VLESS.AddServers") action:@selector(addServersPressed)];
        _addServersItem.deselectAutomatically = true;
        _serversSection = [[TGCollectionMenuSection alloc] initWithItems:@[]];
        UIEdgeInsets insets = _serversSection.insets;
        insets.top = 32.0f;
        _serversSection.insets = insets;
        [self.menuSections addSection:_serversSection];

        _addSubscriptionItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"VLESS.AddSubscription") action:@selector(addSubscriptionPressed)];
        _addSubscriptionItem.deselectAutomatically = true;
        _refreshItem = [[TGButtonCollectionItem alloc] initWithTitle:TGLocalized(@"VLESS.Refresh") action:@selector(refreshPressed)];
        _refreshItem.deselectAutomatically = true;
        _subscriptionsSection = [[TGCollectionMenuSection alloc] initWithItems:@[]];
        [self.menuSections addSection:_subscriptionsSection];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(serversChanged:) name:VLESSSubscriptionsDidChangeNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(subscriptionsInfoChanged:) name:@"VLESSSubscriptionsInfoDidChangeNotification" object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(latencyChanged:) name:VLESSLatencyDidChangeNotification object:nil];

        [self updateItems];
    }
    return self;
}

- (void)dealloc
{
    [_updateTimer invalidate];
    _updateTimer = nil;
    _imagePicker.delegate = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)donePressed
{
    [self dismissViewControllerAnimated:true completion:nil];
}

- (void)serversChanged:(NSNotification *)__unused notification
{
    [self updateItems];
}

+ (NSString *)selectedServerTitle
{
    NSString *line = [VLESSSubscriptions shared].selectedLine;
    VLESSConfig *config = line == nil ? nil : [VLESSConfig configFromURI:line];
    return config.name.length != 0 ? config.name : TGLocalized(@"OnegramCore.VLESSAutomatic");
}

- (void)updateItems
{
    VLESSSubscriptions *store = [VLESSSubscriptions shared];
    NSArray *lines = [store allLines];
    NSSet *manualLines = [NSSet setWithArray:[store manualLines]];
    NSString *selectedLine = store.selectedLine;

    NSMutableArray *serverItems = [[NSMutableArray alloc] init];
    [serverItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"VLESS.Servers")]];
    if (lines.count != 0)
    {
        _automaticItem.isChecked = selectedLine == nil;
        [serverItems addObject:_automaticItem];
    }
    for (NSString *line in lines)
        [serverItems addObject:[self itemForServerLine:line selected:[line isEqualToString:selectedLine] manual:[manualLines containsObject:line]]];
    [serverItems addObject:_addServersItem];
    [serverItems addObject:[[TGCommentCollectionItem alloc] initWithText:TGLocalized(@"VLESS.ServersInfo")]];
    [_serversSection replaceItems:serverItems];
    _serverItems = serverItems;

    NSArray *subscriptions = [store subscriptions];
    NSMutableArray *subscriptionItems = [[NSMutableArray alloc] init];
    [subscriptionItems addObject:[[TGHeaderCollectionItem alloc] initWithTitle:TGLocalized(@"VLESS.Subscriptions")]];
    NSDictionary *premium = store.premium;
    if (premium != nil)
        [subscriptionItems addObject:[self cardForPremium:premium]];
    [subscriptions enumerateObjectsUsingBlock:^(NSDictionary *subscription, NSUInteger __unused index, __unused BOOL *stop)
    {
        [subscriptionItems addObject:[self cardForSubscription:subscription]];
    }];
    [subscriptionItems addObject:_addSubscriptionItem];
    if (subscriptions.count != 0)
    {
        _refreshItem.title = TGLocalized(_refreshing ? @"VLESS.Refreshing" : @"VLESS.Refresh");
        _refreshItem.enabled = !_refreshing;
        [subscriptionItems addObject:_refreshItem];
    }
    [subscriptionItems addObject:[[TGCommentCollectionItem alloc] initWithText:TGLocalized(@"VLESS.SubscriptionsInfo")]];
    [_subscriptionsSection replaceItems:subscriptionItems];

    [self.collectionView reloadData];
}

- (TGVLESSEntryCollectionItem *)itemForServerLine:(NSString *)line selected:(bool)selected manual:(bool)manual
{
    VLESSConfig *config = [VLESSConfig configFromURI:line];
    NSString *unsupportedReason = config == nil ? TGLocalized(@"VLESS.InvalidServer") : [config unsupportedReason];

    TGVLESSEntryCollectionItem *item = [[TGVLESSEntryCollectionItem alloc] init];
    item.title = config.name.length != 0 ? config.name : line;
    item.subtitle = unsupportedReason ?: [config summary];
    item.subtitleIsError = unsupportedReason != nil;
    item.checkable = true;
    item.checked = selected;
    item.line = line;
    item.testable = config != nil && unsupportedReason == nil;
    [self applyLatencyToItem:item];

    __weak TGVLESSServersController *weakSelf = self;
    item.pressed = ^
    {
        __strong TGVLESSServersController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf selectServerLine:line unsupportedReason:unsupportedReason];
    };
    if (manual)
    {
        item.removeRequested = ^
        {
            __strong TGVLESSServersController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf removeServerLine:line];
        };
    }
    return item;
}

- (TGVLESSEntryCollectionItem *)itemForSubscription:(NSDictionary *)subscription index:(NSUInteger)index
{
    NSString *urlString = [subscription objectForKey:@"url"];
    NSURL *url = [NSURL URLWithString:urlString];
    NSString *host = url.host;
    NSString *lastError = [subscription objectForKey:@"lastError"];

    TGVLESSEntryCollectionItem *item = [[TGVLESSEntryCollectionItem alloc] init];
    item.title = host.length != 0 ? host : urlString;
    item.subtitle = lastError.length != 0 ? lastError : [[NSString alloc] initWithFormat:TGLocalized(@"VLESS.ServerCount"), [[subscription objectForKey:@"count"] intValue]];
    item.subtitleIsError = lastError.length != 0;

    __weak TGVLESSServersController *weakSelf = self;
    item.removeRequested = ^
    {
        __strong TGVLESSServersController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf removeSubscriptionAtIndex:index];
    };
    return item;
}

- (void)showMessage:(NSString *)message
{
    if (message.length == 0)
        return;
    [[[UIAlertView alloc] initWithTitle:nil message:message delegate:nil cancelButtonTitle:TGLocalized(@"Common.OK") otherButtonTitles:nil] show];
}

- (void)automaticPressed
{
    NSString *error = nil;
    if (![[VLESSSubscriptions shared] selectLine:nil error:&error])
        [self showMessage:error];
    [self updateItems];
}

- (void)selectServerLine:(NSString *)line unsupportedReason:(NSString *)unsupportedReason
{
    if (unsupportedReason != nil)
    {
        [self showMessage:unsupportedReason];
        return;
    }

    VLESSConfig *config = [VLESSConfig configFromURI:line];
    if (config != nil && [[VLESSCertificateTrust shared] hasChangedCertificateForConfig:config])
    {
        [self presentChangedCertificateForLine:line config:config];
        return;
    }

    NSString *error = nil;
    if (![[VLESSSubscriptions shared] selectLine:line error:&error])
        [self showMessage:error];
    [self updateItems];
}

- (void)removeServerLine:(NSString *)line
{
    NSString *error = nil;
    if (![[VLESSSubscriptions shared] removeManualLine:line error:&error])
        [self showMessage:error];
    [self updateItems];
}

- (void)removeSubscriptionAtIndex:(NSUInteger)index
{
    NSString *error = nil;
    if (![[VLESSSubscriptions shared] removeAtIndex:index error:&error])
        [self showMessage:error];
    [self updateItems];
}

- (void)presentImportForSubscription:(bool)subscription
{
    TGVLESSImportController *controller = [[TGVLESSImportController alloc] initForSubscription:subscription];
    __weak TGVLESSServersController *weakSelf = self;
    controller.saved = ^
    {
        __strong TGVLESSServersController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf importFinished];
    };
    [self.navigationController pushViewController:controller animated:true];
}

- (void)importFinished
{
    [self updateItems];
    if (_enablesVLESSAfterAddingServers && [[VLESSSubscriptions shared] allLines].count != 0)
    {
        _enablesVLESSAfterAddingServers = false;
        [[TGTelegramNetworking instance] setOnegramCoreMode:OGOnegramCoreModeVLESS];
    }
}

- (void)addServersPressed
{
    [self presentImportForSubscription:false];
}

- (void)addSubscriptionPressed
{
    [self presentImportForSubscription:true];
}

- (void)refreshPressed
{
    if (_refreshing)
        return;

    _refreshing = true;
    [self updateItems];
    __weak TGVLESSServersController *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        NSString *report = [[VLESSSubscriptions shared] refreshAllNow];
        dispatch_async(dispatch_get_main_queue(), ^
        {
            __strong TGVLESSServersController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;

            strongSelf->_refreshing = false;
            [strongSelf updateItems];
            [strongSelf showMessage:report];
        });
    });
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [_updateTimer invalidate];
    _updateTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(updateTimerFired) userInfo:nil repeats:true];
    [self updateAutomatically];
}

- (void)viewDidDisappear:(BOOL)animated
{
    [super viewDidDisappear:animated];
    [_updateTimer invalidate];
    _updateTimer = nil;
    [[VLESSLatency shared] updateLines:@[] checkedLines:@[]];
}

- (void)updateTimerFired
{
    [self updateAutomatically];
}

- (void)updateAutomatically
{
    [[VLESSSubscriptions shared] refreshIfStale];
    [self testServers];
}

- (void)testServers
{
    NSMutableArray *lines = [[NSMutableArray alloc] init];
    NSMutableArray *checkedLines = [[NSMutableArray alloc] init];
    NSString *selectedLine = [VLESSSubscriptions shared].selectedLine;
    for (id item in _serverItems)
    {
        if (![item isKindOfClass:[TGVLESSEntryCollectionItem class]])
            continue;
        TGVLESSEntryCollectionItem *entry = (TGVLESSEntryCollectionItem *)item;
        if (!entry.testable || entry.line.length == 0)
            continue;
        [lines addObject:entry.line];
        if ([entry.line isEqualToString:selectedLine])
            [checkedLines addObject:entry.line];
    }
    if (selectedLine.length != 0 && ![checkedLines containsObject:selectedLine])
        [checkedLines addObject:selectedLine];
    [[VLESSLatency shared] updateLines:lines checkedLines:checkedLines];
}

- (void)subscriptionsInfoChanged:(NSNotification *)__unused notification
{
    [self updateItems];
}

- (void)latencyChanged:(NSNotification *)__unused notification
{
    for (id item in _serverItems)
    {
        if ([item isKindOfClass:[TGVLESSEntryCollectionItem class]])
            [self applyLatencyToItem:(TGVLESSEntryCollectionItem *)item];
    }
}

+ (NSString *)formattedBytes:(long long)bytes
{
    double megabytes = (double)bytes * 0.00000095367431640625;
    if (megabytes >= 1024.0)
        return [NSString stringWithFormat:@"%.2f %@", megabytes * 0.0009765625, TGLocalized(@"VLESS.GB")];
    return [NSString stringWithFormat:@"%.1f %@", megabytes, TGLocalized(@"VLESS.MB")];
}

+ (NSString *)formattedDate:(NSDate *)date
{
    static NSDateFormatter *formatter;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        formatter = [[NSDateFormatter alloc] init];
        [formatter setDateStyle:NSDateFormatterShortStyle];
        [formatter setTimeStyle:NSDateFormatterShortStyle];
    });
    return [formatter stringFromDate:date];
}

+ (bool)isImportablePayload:(NSString *)text
{
    if (![text isKindOfClass:[NSString class]])
    {
        text = [[text description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    else
    {
        text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    if ([AWGPremium isKeyText:text])
        return true;
    if ([self isSubscriptionPayload:text])
        return true;
    return [VLESSConfig linesFromText:text].count != 0;
}

+ (bool)isSubscriptionPayload:(NSString *)text
{
    return [VLESSSubscriptions isSubscriptionLink:text];
}

- (TGVLESSSubscriptionCollectionItem *)cardForSubscription:(NSDictionary *)subscription
{
    NSString *urlString = [subscription objectForKey:@"url"];
    NSURL *url = [NSURL URLWithString:urlString];
    NSString *host = url.host;
    NSString *title = [subscription objectForKey:@"title"];
    TGVLESSSubscriptionCollectionItem *card = [[TGVLESSSubscriptionCollectionItem alloc] init];
    card.title = title.length != 0 ? title : (host.length != 0 ? host : urlString);

    id expireValue = [subscription objectForKey:@"expire"];
    [self applyExpiry:[expireValue longLongValue] toCard:card];

    long long total = [[subscription objectForKey:@"total"] longLongValue];
    if (total > 0)
    {
        long long upload = [[subscription objectForKey:@"upload"] longLongValue];
        long long download = [[subscription objectForKey:@"download"] longLongValue];
        long long used = upload + download;
        card.traffic = [NSString stringWithFormat:TGLocalized(@"VLESS.Traffic"),
            [TGVLESSServersController formattedBytes:used],
            [TGVLESSServersController formattedBytes:total]];
        card.trafficProgress = (float)((double)used / (double)total);
    }

    NSString *lastError = [subscription objectForKey:@"lastError"];
    id fetchedValue = [subscription objectForKey:@"fetchedAt"];
    int count = [[subscription objectForKey:@"count"] intValue];
    if (lastError.length != 0)
    {
        card.status = lastError;
        card.statusIsError = true;
    }
    else if (fetchedValue != nil)
    {
        NSDate *date = [NSDate dateWithTimeIntervalSinceReferenceDate:[fetchedValue doubleValue]];
        card.status = [NSString stringWithFormat:TGLocalized(@"VLESS.Updated"),
            [TGVLESSServersController formattedDate:date], (long)count];
    }
    else
    {
        card.status = [NSString stringWithFormat:TGLocalized(@"VLESS.ServerCount"), (long)count];
    }
    NSString *skipped = [subscription objectForKey:@"skipped"];
    if (lastError.length == 0 && skipped.length != 0)
        card.status = [NSString stringWithFormat:@"%@ · %@", card.status, skipped];
    card.announce = [subscription objectForKey:@"announce"];

    __weak TGVLESSServersController *weakSelf = self;
    card.pressed = ^
    {
        __strong TGVLESSServersController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf presentMoreForSubscription:subscription];
    };
    return card;
}

- (void)applyExpiry:(long long)expire toCard:(TGVLESSSubscriptionCollectionItem *)card
{
    long long seconds = expire;
    if (seconds > 100000000000LL)
        seconds /= 1000;
    if (seconds <= 0)
        return;
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    double remaining = (double)seconds - now;
    if (remaining <= 0.0)
    {
        card.expiry = TGLocalized(@"VLESS.Expired");
        card.expiryIsWarning = true;
    }
    else
    {
        int days = (int)ceil(remaining / 86400.0);
        card.expiry = [NSString stringWithFormat:TGLocalized(@"VLESS.DaysLeft"), days];
        card.expiryIsWarning = days < 4;
    }
}

- (TGVLESSSubscriptionCollectionItem *)cardForPremium:(NSDictionary *)premium
{
    TGVLESSSubscriptionCollectionItem *card = [[TGVLESSSubscriptionCollectionItem alloc] init];
    card.title = TGLocalized(@"VLESS.PremiumTitle");
    [self applyExpiry:[[premium objectForKey:@"expire"] longLongValue] toCard:card];
    NSString *country = [premium objectForKey:@"countryName"];
    if (country.length != 0)
        card.status = [NSString stringWithFormat:TGLocalized(@"VLESS.PremiumCountry"), country];
    __weak TGVLESSServersController *weakSelf = self;
    card.pressed = ^
    {
        __strong TGVLESSServersController *strongSelf = weakSelf;
        if (strongSelf != nil)
            [strongSelf presentMoreForPremium];
    };
    return card;
}

- (void)performPremium:(BOOL (^)(NSString **error))work
{
    TGProgressWindow *progress = [[TGProgressWindow alloc] init];
    [progress showWithDelay:0.1];
    __weak TGVLESSServersController *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        @autoreleasepool
        {
            NSString *error = nil;
            bool success = work != nil ? work(&error) : false;
            dispatch_async(dispatch_get_main_queue(), ^
            {
                [progress dismiss:false];
                __strong TGVLESSServersController *strongSelf = weakSelf;
                if (strongSelf == nil)
                    return;
                if (!success)
                    [strongSelf showMessage:error.length != 0 ? error : TGLocalized(@"VLESS.PremiumFailed")];
                [strongSelf updateItems];
            });
        }
    });
}

- (void)presentCountriesForPremium:(NSDictionary *)premium
{
    TGVLESSPremiumCountriesController *controller = [[TGVLESSPremiumCountriesController alloc]
        initWithCountries:[premium objectForKey:@"countries"] current:[premium objectForKey:@"country"]];
    __weak TGVLESSServersController *weakSelf = self;
    controller.picked = ^(NSString *code)
    {
        __strong TGVLESSServersController *strongSelf = weakSelf;
        if (strongSelf == nil || code.length == 0)
            return;
        [strongSelf performPremium:^BOOL(NSString **error) {
            return [[AWGPremium shared] selectCountry:code error:error];
        }];
    };
    [self.navigationController pushViewController:controller animated:true];
}

- (void)presentMoreForPremium
{
    NSDictionary *premium = [[VLESSSubscriptions shared] premium];
    if (premium == nil)
        return;
    NSMutableArray *actions = [[NSMutableArray alloc] init];
    id countries = [premium objectForKey:@"countries"];
    if ([countries isKindOfClass:[NSArray class]] && [(NSArray *)countries count] >= 2)
        [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.PremiumChangeCountry") action:@"country"]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.PremiumRefresh") action:@"refresh"]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.PremiumRemove") action:@"remove" type:TGActionSheetActionTypeDestructive]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"Common.Cancel") action:@"cancel" type:TGActionSheetActionTypeCancel]];
    __weak TGVLESSServersController *weakSelf = self;
    TGCustomActionSheet *sheet = [[TGCustomActionSheet alloc] initWithTitle:nil actions:actions
        actionBlock:^(id __unused target, NSString *action)
        {
            __strong TGVLESSServersController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            if ([action isEqualToString:@"country"])
                [strongSelf presentCountriesForPremium:premium];
            else if ([action isEqualToString:@"refresh"])
                [strongSelf performPremium:^BOOL(NSString **error) {
                    return [[AWGPremium shared] refresh:error];
                }];
            else if ([action isEqualToString:@"remove"])
                [strongSelf performPremium:^BOOL(NSString **error) {
                    NSString *message = nil;
                    BOOL forgotten = [[AWGPremium shared] forget:&message error:error];
                    if (forgotten)
                        [[VLESSSubscriptions shared] storePremium:nil error:NULL];
                    return forgotten;
                }];
        } target:self];
    [sheet showInView:self.view];
}

- (void)applyLatencyToItem:(TGVLESSEntryCollectionItem *)item
{
    VLESSLatency *latency = [VLESSLatency shared];
    if (item.testable && item.line.length != 0)
    {
        item.failure = [latency failureForLine:item.line];
        NSNumber *milliseconds = [latency latencyForLine:item.line];
        if (milliseconds == nil)
        {
            item.latencyText = [latency isTestingLine:item.line] ? @"…" : nil;
            item.latencyColor = nil;
            return;
        }
        int value = [milliseconds intValue];
        if (value < 0)
        {
            item.latencyText = TGLocalized(@"VLESS.LatencyNone");
            item.latencyColor = TGPresentation.current.pallete.collectionMenuDestructiveColor;
            return;
        }
        UIColor *color;
        if (value >= 800)
            color = TGPresentation.current.pallete.collectionMenuDestructiveColor;
        else if (value >= 300)
            color = [UIColor colorWithRed:1.0f green:0.623529f blue:0.039216f alpha:1.0f];
        else
            color = [UIColor colorWithRed:0.203922f green:0.780392f blue:0.349020f alpha:1.0f];
        item.latencyText = [NSString stringWithFormat:TGLocalized(@"VLESS.LatencyFormat"), value];
        item.latencyColor = color;
    }
    else
    {
        item.failure = nil;
        item.latencyText = nil;
        item.latencyColor = nil;
    }
}

- (void)presentChangedCertificateForLine:(NSString *)line config:(VLESSConfig *)config
{
    NSArray *actions = @[
        [[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.TrustCertificate") action:@"trust" type:TGActionSheetActionTypeDestructive],
        [[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"Common.Cancel") action:@"cancel" type:TGActionSheetActionTypeCancel]
    ];
    __weak TGVLESSServersController *weakSelf = self;
    TGCustomActionSheet *sheet = [[TGCustomActionSheet alloc] initWithTitle:TGLocalized(@"VLESS.CertificateChanged")
        actions:actions actionBlock:^(id __unused target, NSString *action)
        {
            __strong TGVLESSServersController *strongSelf = weakSelf;
            if (strongSelf == nil || ![action isEqualToString:@"trust"])
                return;
            [[VLESSCertificateTrust shared] trustChangedCertificateForConfig:config];
            [strongSelf updateItems];
        } target:self];
    [sheet showInView:self.view];
    (void)line;
}

- (NSUInteger)indexOfSubscriptionURL:(NSString *)url
{
    NSArray *subscriptions = [[VLESSSubscriptions shared] subscriptions];
    for (NSUInteger i = 0; i < subscriptions.count; i++)
    {
        if ([[[subscriptions objectAtIndex:i] objectForKey:@"url"] isEqualToString:url])
            return i;
    }
    return NSNotFound;
}

- (void)removeSubscriptionURL:(NSString *)url
{
    NSUInteger index = [self indexOfSubscriptionURL:url];
    if (index == NSNotFound)
        return;
    NSString *error = nil;
    if (![[VLESSSubscriptions shared] removeAtIndex:index error:&error])
        [self showMessage:error];
    [self updateItems];
}

- (void)presentMoreForSubscription:(NSDictionary *)subscription
{
    NSString *urlString = [subscription objectForKey:@"url"];
    NSString *supportURL = [subscription objectForKey:@"supportURL"];
    NSString *siteURL = [subscription objectForKey:@"siteURL"];
    NSMutableArray *actions = [[NSMutableArray alloc] init];
    if (supportURL.length != 0)
        [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.Support") action:@"support"]];
    if (siteURL.length != 0)
        [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.Website") action:@"site"]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.CopyLink") action:@"copy"]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.DeleteSubscription") action:@"delete" type:TGActionSheetActionTypeDestructive]];
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"Common.Cancel") action:@"cancel" type:TGActionSheetActionTypeCancel]];
    __weak TGVLESSServersController *weakSelf = self;
    TGCustomActionSheet *sheet = [[TGCustomActionSheet alloc] initWithTitle:nil actions:actions
        actionBlock:^(id __unused target, NSString *action)
        {
            __strong TGVLESSServersController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            if ([action isEqualToString:@"support"] || [action isEqualToString:@"site"])
            {
                NSString *link = [action isEqualToString:@"support"] ? supportURL : siteURL;
                NSURL *url = [NSURL URLWithString:link];
                NSString *scheme = url.scheme.lowercaseString;
                if (url != nil && ([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"http"]))
                    [[UIApplication sharedApplication] openURL:url];
            }
            else if ([action isEqualToString:@"copy"])
            {
                [UIPasteboard generalPasteboard].string = urlString;
            }
            else if ([action isEqualToString:@"delete"])
            {
                [strongSelf removeSubscriptionURL:urlString];
            }
        } target:self];
    [sheet showInView:self.view];
}

- (void)importPayload:(NSString *)text
{
    text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![TGVLESSServersController isImportablePayload:text])
    {
        [self showMessage:TGLocalized(@"VLESS.NothingToImport")];
        return;
    }
    bool subscription = [TGVLESSServersController isSubscriptionPayload:text];
    TGProgressWindow *progress = [[TGProgressWindow alloc] init];
    [progress showWithDelay:0.1];
    __weak TGVLESSServersController *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        @autoreleasepool
        {
            NSString *error = nil;
            bool success = false;
            NSString *skipped = nil;
            if ([AWGPremium isKeyText:text])
                success = [[AWGPremium shared] activateKey:text error:&error];
            else if (subscription)
                success = [[VLESSSubscriptions shared] addURL:text error:&error] != nil;
            else
                success = [[VLESSSubscriptions shared] addText:text skipped:&skipped error:&error];
            dispatch_async(dispatch_get_main_queue(), ^
            {
                [progress dismiss:false];
                __strong TGVLESSServersController *strongSelf = weakSelf;
                if (strongSelf == nil)
                    return;
                if (success)
                    [strongSelf updateItems];
                else
                    [strongSelf showMessage:error.length != 0 ? error : TGLocalized(@"VLESS.NothingToImport")];
            });
        }
    });
}

- (void)pastePressed
{
    NSString *text = [UIPasteboard generalPasteboard].string;
    if (text.length != 0)
        [self importPayload:text];
    else
        [self showMessage:TGLocalized(@"VLESS.NothingToImport")];
}

- (void)scanPressed
{
    bool camera = [TGQRCodeScanController isAvailable] ||
                  [UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera];
    bool photo = [UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary];
    NSMutableArray *actions = [[NSMutableArray alloc] init];
    if (camera)
        [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.QRCamera") action:@"camera"]];
    if (photo)
        [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"VLESS.QRPhoto") action:@"photo"]];
    if (actions.count == 0)
    {
        [self showMessage:TGLocalized(@"Devices.CameraUnavailable")];
        return;
    }
    [actions addObject:[[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"Common.Cancel") action:@"cancel" type:TGActionSheetActionTypeCancel]];
    __weak TGVLESSServersController *weakSelf = self;
    TGCustomActionSheet *sheet = [[TGCustomActionSheet alloc] initWithTitle:nil actions:actions
        actionBlock:^(id __unused target, NSString *action)
        {
            __strong TGVLESSServersController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            if ([action isEqualToString:@"camera"])
                [strongSelf scanWithCamera];
            else if ([action isEqualToString:@"photo"])
                [strongSelf presentImagePickerWithSourceType:UIImagePickerControllerSourceTypePhotoLibrary];
        } target:self];
    [sheet showInView:self.view];
}

- (void)scanWithCamera
{
    if (self.modalViewController != nil)
        return;
    TGAccessChecker *checker = [[TGAccessChecker alloc] init];
    bool authorized = [checker checkCameraAuthorizationStatusForIntent:TGCameraAccessIntentDefault alertDismissCompletion:nil];
    if (!authorized)
        return;
    if ([TGQRCodeScanController isAvailable])
    {
        TGQRCodeScanController *controller = [[TGQRCodeScanController alloc]
            initWithTitle:TGLocalized(@"VLESS.ScanQR") hint:TGLocalized(@"VLESS.QRHint") invalidHint:TGLocalized(@"VLESS.QRInvalid")];
        controller.payloadFilter = ^bool(NSString *payload)
        {
            return [TGVLESSServersController isImportablePayload:payload];
        };
        AWGBundleFrames *frames = [[AWGBundleFrames alloc] init];
        controller.payloadAssembler = ^NSString *(NSString *payload, NSString **hint)
        {
            int result = [frames addText:payload];
            if (result == 2)
                return [frames joinedText];
            if (result == 1 && hint != NULL)
            {
                *hint = [NSString stringWithFormat:@"%u/%u", [frames received], [frames expected]];
                return nil;
            }
            return nil;
        };
        __weak TGVLESSServersController *weakSelf = self;
        controller.completion = ^(NSString *payload)
        {
            __strong TGVLESSServersController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            [strongSelf dismissViewControllerAnimated:true completion:nil];
            [strongSelf importPayload:payload];
        };
        TGPresentViewController(self, controller, true, nil);
    }
    else
    {
        [self presentImagePickerWithSourceType:UIImagePickerControllerSourceTypeCamera];
    }
}

- (void)presentImagePickerWithSourceType:(UIImagePickerControllerSourceType)sourceType
{
    if (_imagePicker != nil || self.modalViewController != nil)
        return;
    if (![UIImagePickerController isSourceTypeAvailable:sourceType])
        return;
    _imagePicker = [[UIImagePickerController alloc] init];
    _imagePicker.sourceType = sourceType;
    _imagePicker.delegate = self;
    _imagePicker.allowsEditing = false;
    TGPresentViewController(self, _imagePicker, true, nil);
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker
{
    picker.delegate = nil;
    _imagePicker = nil;
    TGDismissViewController(self, true, nil);
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info
{
    UIImage *image = [info objectForKey:UIImagePickerControllerOriginalImage];
    picker.delegate = nil;
    _imagePicker = nil;
    TGDismissViewController(self, true, nil);
    TGProgressWindow *progress = [[TGProgressWindow alloc] init];
    [progress showWithDelay:0.1];
    __weak TGVLESSServersController *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        @autoreleasepool
        {
            NSString *payload = TGVLESSQRCodeFromImage(image);
            dispatch_async(dispatch_get_main_queue(), ^
            {
                [progress dismiss:false];
                __strong TGVLESSServersController *strongSelf = weakSelf;
                if (strongSelf == nil)
                    return;
                if (payload.length != 0)
                    [strongSelf importPayload:payload];
                else
                    [strongSelf showMessage:TGLocalized(@"VLESS.QRInvalid")];
            });
        }
    });
}

@end
