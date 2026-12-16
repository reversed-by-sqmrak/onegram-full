#import "TGPeerQRCodeController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGLetteredAvatarView.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGProgressWindow.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDateUtils.h"

#import "../OnegramPlatform/OGPlatformUIKit.h"
#import "TGActionSheet.h"
#import "TGCustomActionSheet.h"
#import "TGPresentation.h"
#import "TGQRCodeImage.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"
#import "TGTLDynamic.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGModernButton.h"

static const int TGPeerQRCodeThemeColors[6][2] =
{
    { 0x5ba9f5, 0x3a63d4 },
    { 0x78cf6a, 0x269c6a },
    { 0xb486f5, 0x6b4bd6 },
    { 0xf6b45b, 0xe2604b },
    { 0xf28fb6, 0xbf4aa9 },
    { 0x4b5d73, 0x1c2632 }
};

@implementation TGPeerQRCodeController
{
    int64_t _peerId;
    NSString *_title;
    NSString *_username;
    NSString *_firstName;
    NSString *_lastName;
    NSString *_photoUrl;
    bool _isUser;
    bool _isSelf;
    NSString *_link;
    int _linkExpires;
    unsigned int _themeIndex;
    UIView *_contentView;
    CAGradientLayer *_gradientLayer;
    UIView *_cardView;
    UIView *_codeBackgroundView;
    UIImageView *_codeView;
    UIActivityIndicatorView *_activityIndicator;
    UILabel *_nameLabel;
    UIView *_avatarBackgroundView;
    TGLetteredAvatarView *_avatarView;
    UILabel *_expiryLabel;
    NSArray *_themeButtons;
    TGModernButton *_shareButton;
    SMetaDisposable *_linkDisposable;
    NSTimer *_expiryTimer;
}

+ (UIImage *)navigationIconWithColor:(UIColor *)color
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(22.0f, 22.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(context, color.CGColor);
    CGContextSetFillColorWithColor(context, color.CGColor);
    CGContextSetLineWidth(context, 1.6f);
    CGRect rects[3] =
    {
        CGRectMake(2.0f, 2.0f, 7.0f, 7.0f),
        CGRectMake(13.0f, 2.0f, 7.0f, 7.0f),
        CGRectMake(2.0f, 13.0f, 7.0f, 7.0f)
    };
    for (int index = 0; index < 3; index++)
    {
        CGContextStrokeRect(context, rects[index]);
        CGContextFillRect(context, CGRectInset(rects[index], 2.3f, 2.3f));
    }
    CGRect squares[4] =
    {
        CGRectMake(12.5f, 12.5f, 3.0f, 3.0f),
        CGRectMake(17.0f, 12.5f, 3.0f, 3.0f),
        CGRectMake(12.5f, 17.0f, 3.0f, 3.0f),
        CGRectMake(17.0f, 17.0f, 3.0f, 3.0f)
    };
    for (int index = 0; index < 4; index++)
        CGContextFillRect(context, squares[index]);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (instancetype)initWithUser:(TGUser *)user
{
    self = [super init];
    if (self != nil)
    {
        _peerId = user.uid;
        _isUser = true;
        _isSelf = user.uid == TGTelegraphInstance.clientUserId;
        _title = user.displayName;
        _username = user.userName;
        _firstName = user.firstName;
        _lastName = user.lastName;
        _photoUrl = user.photoFullUrlSmall.length != 0 ? user.photoFullUrlSmall : user.photoUrlSmall;
        [self commonInit];
    }
    return self;
}

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _peerId = conversation.conversationId;
        _title = conversation.chatTitle;
        _username = conversation.username;
        _photoUrl = conversation.chatPhotoFullSmall.length != 0 ? conversation.chatPhotoFullSmall : conversation.chatPhotoSmall;
        [self commonInit];
    }
    return self;
}

- (void)commonInit
{
    _linkDisposable = [[SMetaDisposable alloc] init];
    id storedTheme = [[NSUserDefaults standardUserDefaults] objectForKey:@"TGPeerQRCodeTheme"];
    unsigned int themeIndex = 0;
    if ([storedTheme isKindOfClass:[NSNumber class]])
    {
        themeIndex = [storedTheme unsignedIntegerValue];
        if (themeIndex >= 5)
            themeIndex = 5;
    }
    _themeIndex = themeIndex;
    if (_username.length != 0)
        _link = [@"https://t.me/" stringByAppendingString:_username];
    [self setTitleText:TGLocalized(@"PeerQRCode.Title")];
}

- (void)dealloc
{
    [_linkDisposable dispose];
    [_expiryTimer invalidate];
}

- (UIColor *)themeColorAtIndex:(unsigned int)index component:(unsigned int)component
{
    if (index == 0)
    {
        CGColorRef accentColor = [TGPresentation current].pallete.accentColor.CGColor;
        if (accentColor != NULL && CGColorGetNumberOfComponents(accentColor) >= 3)
        {
            const CGFloat *components = CGColorGetComponents(accentColor);
            if (component != 0)
                return [UIColor colorWithRed:components[0] * 0.78f green:components[1] * 0.78f blue:components[2] * 0.78f alpha:1.0f];
            return [UIColor colorWithRed:components[0] + (1.0f - components[0]) * 0.25f green:components[1] + (1.0f - components[1]) * 0.25f blue:components[2] + (1.0f - components[2]) * 0.25f alpha:1.0f];
        }
    }
    unsigned int clampedIndex = MIN(index, 5U);
    unsigned int clampedComponent = component != 0 ? 1U : 0U;
    int value = TGPeerQRCodeThemeColors[clampedIndex][clampedComponent];
    return [UIColor colorWithRed:(CGFloat)((value >> 16) & 0xff) / 255.0f green:(CGFloat)((value >> 8) & 0xff) / 255.0f blue:(CGFloat)(value & 0xff) / 255.0f alpha:1.0f];
}

- (void)loadView
{
    [super loadView];

    self.view.backgroundColor = [UIColor blackColor];

    _contentView = [[UIView alloc] initWithFrame:self.view.bounds];
    _contentView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_contentView];

    _gradientLayer = [CAGradientLayer layer];
    _gradientLayer.startPoint = CGPointMake(0.0f, 0.0f);
    _gradientLayer.endPoint = CGPointMake(1.0f, 1.0f);
    [_contentView.layer addSublayer:_gradientLayer];

    TGPresentationPallete *pallete = [TGPresentation current].pallete;
    UIColor *cardColor = pallete.isDark ? pallete.backgroundColor : [UIColor whiteColor];

    _cardView = [[UIView alloc] init];
    _cardView.backgroundColor = cardColor;
    _cardView.layer.cornerRadius = 24.0f;
    [_contentView addSubview:_cardView];

    _codeBackgroundView = [[UIView alloc] init];
    _codeBackgroundView.backgroundColor = [UIColor whiteColor];
    _codeBackgroundView.layer.cornerRadius = 12.0f;
    [_cardView addSubview:_codeBackgroundView];

    _codeView = [[UIImageView alloc] init];
    _codeView.contentMode = UIViewContentModeScaleAspectFit;
    [_cardView addSubview:_codeView];

    _activityIndicator = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    _activityIndicator.hidesWhenStopped = true;
    [_cardView addSubview:_activityIndicator];

    _nameLabel = [[UILabel alloc] init];
    _nameLabel.backgroundColor = [UIColor clearColor];
    _nameLabel.font = TGBoldSystemFontOfSize(22.0f);
    _nameLabel.textAlignment = NSTextAlignmentCenter;
    _nameLabel.adjustsFontSizeToFitWidth = true;
    _nameLabel.minimumFontSize = 13.0f;
    _nameLabel.text = _username.length != 0 ? [@"@" stringByAppendingString:_username].uppercaseString : _title.uppercaseString;
    [_cardView addSubview:_nameLabel];

    _avatarBackgroundView = [[UIView alloc] init];
    _avatarBackgroundView.backgroundColor = cardColor;
    [_contentView addSubview:_avatarBackgroundView];

    _avatarView = [[TGLetteredAvatarView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 80.0f, 80.0f)];
    [_avatarView setSingleFontSize:32.0f doubleFontSize:32.0f useBoldFont:true];
    _avatarView.fadeTransition = true;
    [_contentView addSubview:_avatarView];
    [self loadAvatar];

    _expiryLabel = [[UILabel alloc] init];
    _expiryLabel.backgroundColor = [UIColor clearColor];
    _expiryLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.85f];
    _expiryLabel.font = TGSystemFontOfSize(13.0f);
    _expiryLabel.textAlignment = NSTextAlignmentCenter;
    _expiryLabel.numberOfLines = 2;
    [_contentView addSubview:_expiryLabel];

    NSMutableArray *themeButtons = [[NSMutableArray alloc] init];
    for (int index = 0; index < 6; index++)
    {
        UIButton *button = [[UIButton alloc] init];
        button.tag = index;
        button.adjustsImageWhenHighlighted = false;
        [button addTarget:self action:@selector(themeButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:button];
        [themeButtons addObject:button];
    }
    _themeButtons = themeButtons;

    _shareButton = [[TGModernButton alloc] init];
    _shareButton.modernHighlight = true;
    _shareButton.backgroundColor = cardColor;
    _shareButton.layer.cornerRadius = 12.0f;
    _shareButton.titleLabel.font = TGMediumSystemFontOfSize(17.0f);
    [_shareButton setTitle:TGLocalized(@"PeerQRCode.Share") forState:UIControlStateNormal];
    [_shareButton addTarget:self action:@selector(sharePressed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_shareButton];

    if (![self _updateControllerInset:false])
        [self controllerInsetUpdated:UIEdgeInsetsZero];

    [self applyTheme:false];
    if (_link == nil)
        [self requestContactLink];
}

- (void)loadAvatar
{
    UIImage *placeholder = [[TGPresentation current].images avatarPlaceholderWithDiameter:80.0f];
    if (_photoUrl.length != 0)
    {
        [_avatarView loadImage:_photoUrl filter:@"circle:80x80" placeholder:placeholder];
    }
    else if (_isUser)
    {
        [_avatarView loadUserPlaceholderWithSize:CGSizeMake(80.0f, 80.0f) uid:_peerId firstName:_firstName lastName:_lastName placeholder:placeholder];
    }
    else
    {
        [_avatarView loadGroupPlaceholderWithSize:CGSizeMake(80.0f, 80.0f) conversationId:_peerId title:_title placeholder:placeholder];
    }
}

- (UIImage *)themeSwatchImageAtIndex:(unsigned int)index selected:(bool)selected
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(36.0f, 36.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);

    CGFloat inset = selected ? 5.0f : 2.0f;
    CGFloat diameter = selected ? 26.0f : 32.0f;
    CGRect rect = CGRectMake(inset, inset, diameter, diameter);
    CGContextAddEllipseInRect(context, rect);
    CGContextClip(context);

    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    UIColor *firstColor = [self themeColorAtIndex:index component:0];
    UIColor *secondColor = [self themeColorAtIndex:index component:1];
    NSArray *colors = @[(id)firstColor.CGColor, (id)secondColor.CGColor];
    CGGradientRef gradient = CGGradientCreateWithColors(colorSpace, (__bridge CFArrayRef)colors, NULL);
    CGContextDrawLinearGradient(context, gradient, CGPointMake(inset, inset), CGPointMake(CGRectGetMaxX(rect), CGRectGetMaxY(rect)), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(colorSpace);
    CGContextRestoreGState(context);

    if (selected)
    {
        CGContextSetStrokeColorWithColor(context, [UIColor whiteColor].CGColor);
        CGContextSetLineWidth(context, 2.0f);
        CGContextStrokeEllipseInRect(context, CGRectMake(1.0f, 1.0f, 34.0f, 34.0f));
    }

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (void)applyTheme:(bool)animated
{
    UIColor *firstColor = [self themeColorAtIndex:_themeIndex component:0];
    UIColor *secondColor = [self themeColorAtIndex:_themeIndex component:1];

    [CATransaction begin];
    [CATransaction setDisableActions:!animated];
    _gradientLayer.colors = @[(id)firstColor.CGColor, (id)secondColor.CGColor];
    [CATransaction commit];

    UIColor *textColor = [TGPresentation current].pallete.isDark ? firstColor : secondColor;
    _nameLabel.textColor = textColor;
    [_shareButton setTitleColor:textColor forState:UIControlStateNormal];

    for (UIButton *button in _themeButtons)
        [button setImage:[self themeSwatchImageAtIndex:(unsigned int)button.tag selected:button.tag == (NSInteger)_themeIndex] forState:UIControlStateNormal];

    [self renderCode];
}

- (void)renderCode
{
    CGFloat side = _codeView.bounds.size.width;
    if (_link.length != 0 && side >= 1.0f)
    {
        [_activityIndicator stopAnimating];
        _codeView.image = [TGQRCodeImage imageWithString:_link side:side foregroundColor:[self themeColorAtIndex:_themeIndex component:1] backgroundColor:[UIColor whiteColor] icon:[TGQRCodeImage applicationIcon]];
    }
    else
    {
        _codeView.image = nil;
        if (_link.length == 0)
            [_activityIndicator startAnimating];
    }
}

- (void)themeButtonPressed:(UIButton *)button
{
    NSInteger tag = button.tag;
    if (tag != (NSInteger)_themeIndex && tag >= 0 && tag <= 5)
    {
        _themeIndex = (unsigned int)tag;
        [[NSUserDefaults standardUserDefaults] setObject:@(tag) forKey:@"TGPeerQRCodeTheme"];
        [self applyTheme:true];
    }
}

- (void)controllerInsetUpdated:(UIEdgeInsets)previousInset
{
    [super controllerInsetUpdated:previousInset];
    [self layoutContent];
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];
    [self layoutContent];
}

- (void)layoutContent
{
    CGRect bounds = self.view.bounds;
    UIEdgeInsets inset = self.controllerInset;
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;

    _gradientLayer.frame = _contentView.bounds;

    CGFloat availableHeight = height - inset.top - inset.bottom;
    bool compact = availableHeight < 440.0f;

    CGFloat shareWidth = MIN(340.0f, width - 48.0f);
    CGFloat shareMargin = compact ? 12.0f : 24.0f;
    CGFloat shareY = height - inset.bottom - shareMargin - 50.0f;
    _shareButton.frame = CGRectMake(floorf((width - shareWidth) / 2.0f), shareY, shareWidth, 50.0f);

    CGFloat themeMargin = compact ? 10.0f : 18.0f;
    CGFloat themeY = CGRectGetMinY(_shareButton.frame) - themeMargin - 36.0f;
    NSUInteger themeButtonCount = _themeButtons.count;
    if (themeButtonCount != 0)
    {
        CGFloat totalThemeWidth = (CGFloat)themeButtonCount * 46.0f - 10.0f;
        CGFloat themeX = floorf((width - totalThemeWidth) / 2.0f);
        for (NSUInteger index = 0; index < themeButtonCount; index++)
        {
            UIButton *button = _themeButtons[index];
            button.frame = CGRectMake(themeX + (CGFloat)index * 46.0f, themeY, 36.0f, 36.0f);
        }
    }

    bool hasExpiryText = _expiryLabel.text.length != 0;
    CGFloat avatarDiameter = compact ? 64.0f : 80.0f;
    CGFloat themeGap = compact ? 8.0f : 16.0f;
    CGFloat topGap = compact ? 8.0f : 20.0f;
    CGFloat expiryReserve = hasExpiryText ? 34.0f : 0.0f;
    CGFloat cardPadding = compact ? 18.0f : 24.0f;
    CGFloat avatarRadius = avatarDiameter / 2.0f;

    CGFloat cardBottomLimit = themeY - themeGap;
    CGFloat contentTop = inset.top + topGap;
    CGFloat available = cardBottomLimit - expiryReserve - contentTop;

    CGFloat codeSide = available - avatarRadius * 2.0f - cardPadding * 2.0f - 30.0f;
    CGFloat maxCodeSide = MIN(width - 64.0f, 300.0f) - cardPadding * 2.0f;
    if (maxCodeSide < codeSide)
        codeSide = maxCodeSide;
    codeSide = floorf(MAX(100.0f, codeSide));

    CGFloat codeTop = avatarRadius + 12.0f;
    CGFloat nameTop = codeTop + codeSide + 10.0f;
    CGFloat cardHeight = cardPadding + (nameTop + 30.0f) - 6.0f;
    CGFloat cardWidth = cardPadding * 2.0f + codeSide;
    CGFloat verticalSlack = floorf((available - (avatarRadius + cardHeight)) / 2.0f);
    if (verticalSlack < 0.0f)
        verticalSlack = 0.0f;
    CGFloat avatarY = contentTop + verticalSlack;
    CGFloat cardY = avatarRadius + avatarY;

    _cardView.frame = CGRectMake(floorf((width - cardWidth) / 2.0f), cardY, cardWidth, cardHeight);
    _codeView.frame = CGRectMake(cardPadding, codeTop, codeSide, codeSide);
    _codeBackgroundView.frame = CGRectInset(_codeView.frame, -8.0f, -8.0f);
    _activityIndicator.center = CGPointMake(CGRectGetMidX(_codeView.frame), CGRectGetMidY(_codeView.frame));
    _nameLabel.frame = CGRectMake(12.0f, CGRectGetMaxY(_codeView.frame) + 10.0f, cardWidth - 24.0f, 30.0f);

    CGFloat avatarBackgroundSize = avatarDiameter + 8.0f;
    _avatarBackgroundView.frame = CGRectMake(floorf((width - avatarBackgroundSize) / 2.0f), avatarY - 4.0f, avatarBackgroundSize, avatarBackgroundSize);
    _avatarBackgroundView.layer.cornerRadius = avatarBackgroundSize / 2.0f;

    _avatarView.frame = CGRectMake(floorf((width - avatarDiameter) / 2.0f), avatarY, avatarDiameter, avatarDiameter);
    _expiryLabel.frame = CGRectMake(20.0f, CGRectGetMaxY(_cardView.frame) + 8.0f, width - 48.0f, expiryReserve);

    UIImage *image = _codeView.image;
    if (image == nil || floorf(image.size.width) != codeSide)
        [self renderCode];
}

- (void)requestContactLink
{
    if (!_isSelf)
        return;

    [_activityIndicator startAnimating];
    __weak TGPeerQRCodeController *weakSelf = self;
    SSignal *signal = [[TGTLDynamicRpc requestSignalWithMethod:@"contacts.exportContactToken" parameters:@{}] deliverOn:[SQueue mainQueue]];
    _linkDisposable.disposable = [signal startWithNext:^(id result)
    {
        TGPeerQRCodeController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        if ([result isKindOfClass:[TGTLDynamicObject class]] && [(TGTLDynamicObject *)result isConstructor:@"exportedContactToken"])
        {
            strongSelf->_link = [(TGTLDynamicObject *)result stringField:@"url"];
            strongSelf->_linkExpires = [(TGTLDynamicObject *)result int32Field:@"expires"];
            [strongSelf updateExpiry];
            [strongSelf renderCode];
        }
    } error:^(__unused id error)
    {
        TGPeerQRCodeController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        [strongSelf->_activityIndicator stopAnimating];
        strongSelf->_expiryLabel.text = TGLocalized(@"PeerQRCode.LoadFailed");
        [strongSelf.view setNeedsLayout];
    } completed:nil];
}

- (void)updateExpiry
{
    [_expiryTimer invalidate];
    _expiryTimer = nil;
    if (_linkExpires <= 0)
    {
        _expiryLabel.text = nil;
        return;
    }

    _expiryLabel.text = [NSString stringWithFormat:TGLocalized(@"PeerQRCode.ContactLinkExpires"), [TGDateUtils stringForShortTime:_linkExpires]];
    NSTimeInterval remaining = (double)_linkExpires - [[TGTelegramNetworking instance] approximateRemoteTime];
    if (remaining < 1.0)
        remaining = 1.0;
    _expiryTimer = [NSTimer scheduledTimerWithTimeInterval:remaining target:self selector:@selector(linkExpired) userInfo:nil repeats:false];
    [self.view setNeedsLayout];
}

- (void)linkExpired
{
    _expiryTimer = nil;
    _link = nil;
    _codeView.image = nil;
    [self requestContactLink];
}

- (UIImage *)shareImage
{
    UIGraphicsBeginImageContextWithOptions(_contentView.bounds.size, true, 0.0f);
    [_contentView.layer renderInContext:UIGraphicsGetCurrentContext()];
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (void)sharePressed
{
    if (_link.length == 0)
        return;

    UIImage *image = [self shareImage];
    NSString *link = _link;
    if (image != nil && OGPlatformPresentActivityItems(self, @[image], _shareButton, _shareButton.bounds, nil, 15, nil))
        return;

    TGActionSheetAction *saveAction = [[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"PeerQRCode.SaveImage") action:@"save"];
    TGActionSheetAction *copyAction = [[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"PeerQRCode.CopyLink") action:@"copy"];
    TGActionSheetAction *cancelAction = [[TGActionSheetAction alloc] initWithTitle:TGLocalized(@"Common.Cancel") action:@"cancel" type:TGActionSheetActionTypeCancel];
    TGCustomActionSheet *sheet = [[TGCustomActionSheet alloc] initWithTitle:nil actions:@[saveAction, copyAction, cancelAction] actionBlock:^(__unused id target, NSString *action)
    {
        if ([action isEqualToString:@"save"])
        {
            if (image != nil)
            {
                UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil);
                [[[TGProgressWindow alloc] init] dismissWithSuccess];
            }
        }
        else if ([action isEqualToString:@"copy"])
        {
            [UIPasteboard generalPasteboard].string = link;
            [[[TGProgressWindow alloc] init] dismissWithSuccess];
        }
    } target:self];
    [sheet showInView:self.view];
}

@end
