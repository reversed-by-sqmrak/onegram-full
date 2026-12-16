#import "TGLoginQRController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGModernButton.h"

#import "../OnegramRuntime/OGRemoteClock.h"
#import "TGAccountSwitcher.h"
#import "TGAccountSwitcherPanel.h"
#import "TGAppDelegate.h"
#import "TGLoginPasswordController.h"
#import "TGLoginPhoneController.h"
#import "TGOnegramCoreController.h"
#import "TGPresentation.h"
#import "TGQRCodeImage.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"

static NSString *TGLoginQRBase64UrlString(NSData *data)
{
    static const char table[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    const uint8_t *bytes = data.bytes;
    NSUInteger length = data.length;
    NSMutableString *result = [[NSMutableString alloc] initWithCapacity:(length / 3) * 4 + 4];
    NSUInteger index = 0;
    while (index + 3 <= length)
    {
        uint32_t value = ((uint32_t)bytes[index] << 16) | ((uint32_t)bytes[index + 1] << 8) | (uint32_t)bytes[index + 2];
        [result appendFormat:@"%c%c%c%c", table[(value >> 18) & 0x3f], table[(value >> 12) & 0x3f], table[(value >> 6) & 0x3f], table[value & 0x3f]];
        index += 3;
    }
    NSUInteger remaining = length - index;
    if (remaining == 1)
    {
        uint32_t value = (uint32_t)bytes[index] << 16;
        [result appendFormat:@"%c%c", table[(value >> 18) & 0x3f], table[(value >> 12) & 0x3f]];
    }
    else if (remaining == 2)
    {
        uint32_t value = ((uint32_t)bytes[index] << 16) | ((uint32_t)bytes[index + 1] << 8);
        [result appendFormat:@"%c%c%c", table[(value >> 18) & 0x3f], table[(value >> 12) & 0x3f], table[(value >> 6) & 0x3f]];
    }
    return result;
}

@implementation TGLoginQRController
{
    UILabel *_titleLabel;
    UIView *_codeContainerView;
    UIImageView *_codeImageView;
    UIActivityIndicatorView *_activityIndicator;
    UILabel *_statusLabel;
    NSArray *_stepBadgeViews;
    NSArray *_stepLabels;
    TGModernButton *_phoneButton;
    UIButton *_onegramCoreButton;
    NSData *_token;
    NSTimer *_refreshTimer;
    NSObject *_requestToken;
    id _loginTokenObserver;
    bool _requestInProgress;
    bool _refreshPending;
    bool _passwordControllerPresented;
}

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        if (iosMajorVersion() >= 7)
            self.automaticallyAdjustsScrollViewInsets = false;
        [self setWantsFullScreenLayout:true];
        TGIOS6SetQRLoginFlowActive(true);
        _onegramCoreButton = [TGOnegramCoreController lockButtonWithTarget:self action:@selector(onegramCoreButtonPressed)];
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:_onegramCoreButton];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onegramCoreStateChanged:) name:OGOnegramCoreDidChangeNotification object:nil];

        __weak TGLoginQRController *weakSelf = self;
        _loginTokenObserver = [[NSNotificationCenter defaultCenter] addObserverForName:TGLoginTokenUpdatedNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(__unused NSNotification *notification)
        {
            TGLoginQRController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf refreshLoginToken];
        }];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (_loginTokenObserver != nil)
        [[NSNotificationCenter defaultCenter] removeObserver:_loginTokenObserver];
    TGIOS6SetQRLoginFlowActive(false);
    [_refreshTimer invalidate];
    if (_requestToken != nil)
        [TGTelegraphInstance cancelRequestByToken:_requestToken softCancel:true];
}

- (UILabel *)labelWithFont:(UIFont *)font color:(UIColor *)color
{
    UILabel *label = [[UILabel alloc] init];
    label.backgroundColor = [UIColor clearColor];
    label.font = font;
    label.textColor = color;
    label.numberOfLines = 0;
    return label;
}

- (void)loadView
{
    [super loadView];

    TGPresentationPallete *pallete = [TGPresentation current].pallete;
    self.view.backgroundColor = pallete.backgroundColor;

    _titleLabel = [self labelWithFont:TGBoldSystemFontOfSize(22.0f) color:pallete.textColor];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.text = TGLocalized(@"Login.QRCodeTitle");
    [self.view addSubview:_titleLabel];

    _codeContainerView = [[UIView alloc] init];
    _codeContainerView.backgroundColor = [UIColor whiteColor];
    _codeContainerView.layer.cornerRadius = 12.0f;
    [self.view addSubview:_codeContainerView];

    _codeImageView = [[UIImageView alloc] init];
    _codeImageView.contentMode = UIViewContentModeScaleAspectFit;
    _codeImageView.alpha = 0.0f;
    [_codeContainerView addSubview:_codeImageView];

    _activityIndicator = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    _activityIndicator.hidesWhenStopped = true;
    [_activityIndicator startAnimating];
    [_codeContainerView addSubview:_activityIndicator];

    _statusLabel = [self labelWithFont:TGSystemFontOfSize(13.0f) color:pallete.secondaryTextColor];
    _statusLabel.textAlignment = NSTextAlignmentCenter;
    _statusLabel.numberOfLines = 1;
    [self.view addSubview:_statusLabel];

    NSMutableArray *stepBadgeViews = [[NSMutableArray alloc] init];
    NSMutableArray *stepLabels = [[NSMutableArray alloc] init];
    for (int index = 1; index < 4; index++)
    {
        UILabel *badge = [self labelWithFont:TGBoldSystemFontOfSize(13.0f) color:pallete.accentContrastColor];
        badge.textAlignment = NSTextAlignmentCenter;
        badge.numberOfLines = 1;
        badge.backgroundColor = pallete.accentColor;
        badge.layer.cornerRadius = 10.0f;
        badge.layer.masksToBounds = true;
        badge.text = [NSString stringWithFormat:@"%d", index];
        [self.view addSubview:badge];
        [stepBadgeViews addObject:badge];

        UILabel *label = [self labelWithFont:TGSystemFontOfSize(14.0f) color:pallete.textColor];
        label.text = TGLocalized([NSString stringWithFormat:@"Login.QRCodeStep%d", index]);
        [self.view addSubview:label];
        [stepLabels addObject:label];
    }
    _stepBadgeViews = stepBadgeViews;
    _stepLabels = stepLabels;

    _phoneButton = [[TGModernButton alloc] init];
    _phoneButton.modernHighlight = true;
    [_phoneButton setTitle:TGLocalized(@"Login.PhoneLogin") forState:UIControlStateNormal];
    [_phoneButton setTitleColor:pallete.accentColor forState:UIControlStateNormal];
    _phoneButton.titleLabel.font = TGMediumSystemFontOfSize(17.0f);
    [_phoneButton addTarget:self action:@selector(phoneButtonPressed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_phoneButton];

    [self layoutViews];
}

- (CGFloat)topInset
{
    UINavigationBar *navigationBar = self.navigationController.navigationBar;
    if (navigationBar != nil && !self.navigationController.isNavigationBarHidden && navigationBar.superview != nil)
    {
        CGRect navigationBarFrame = [self.view convertRect:navigationBar.frame fromView:navigationBar.superview];
        CGFloat maxY = CGRectGetMaxY(navigationBarFrame);
        return maxY > 0.0f ? maxY : 0.0f;
    }

    if (iosMajorVersion() <= 6)
        return self.wantsFullScreenLayout ? 20.0f : 0.0f;
    return 20.0f;
}

- (void)layoutViews
{
    CGRect bounds = self.view.bounds;
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;
    bool compact = height <= 480.0f;

    CGFloat contentWidth = MIN(width - (compact ? 48.0f : 64.0f), 360.0f);
    CGFloat contentX = floorf((width - contentWidth) * 0.5f);
    CGFloat bottomInset = compact ? 8.0f : 20.0f;

    _phoneButton.frame = CGRectMake(contentX, height - bottomInset - 44.0f, contentWidth, 44.0f);

    CGFloat stepSpacing = compact ? 6.0f : 10.0f;
    NSMutableArray *stepHeights = [[NSMutableArray alloc] init];
    CGFloat totalStepHeight = 0.0f;
    for (UILabel *label in _stepLabels)
    {
        CGSize size = [label.text sizeWithFont:label.font constrainedToSize:CGSizeMake(contentWidth - 30.0f, 200.0f) lineBreakMode:NSLineBreakByWordWrapping];
        CGFloat stepHeight = ceilf(size.height);
        if (stepHeight < 20.0f)
            stepHeight = 20.0f;
        [stepHeights addObject:@(stepHeight)];
        totalStepHeight += stepHeight;
    }
    if (_stepLabels.count > 1)
        totalStepHeight += stepSpacing * (CGFloat)(_stepLabels.count - 1);

    CGFloat topSpacing = compact ? 4.0f : 16.0f;
    CGFloat gapTitleCode = compact ? 8.0f : 18.0f;
    CGFloat statusHeight = compact ? 14.0f : 18.0f;
    CGFloat gapStatusSteps = compact ? 6.0f : 18.0f;
    CGFloat bottomGap = compact ? 6.0f : 16.0f;
    CGFloat topInset = [self topInset];

    CGSize titleSize = [_titleLabel.text sizeWithFont:_titleLabel.font constrainedToSize:CGSizeMake(contentWidth, 80.0f) lineBreakMode:NSLineBreakByWordWrapping];
    CGFloat titleHeight = ceilf(titleSize.height);
    CGFloat phoneMinY = CGRectGetMinY(_phoneButton.frame);
    CGFloat topStart = topInset + topSpacing;
    CGFloat availableHeight = phoneMinY - bottomGap - topStart - titleHeight - gapTitleCode - statusHeight - gapStatusSteps - totalStepHeight;

    CGFloat maxCodeSide = MIN(contentWidth - 16.0f, 280.0f);
    CGFloat codeSide = floorf(MIN(availableHeight, maxCodeSide));
    if (codeSide < 120.0f)
        codeSide = 120.0f;

    CGFloat totalContentHeight = totalStepHeight + gapStatusSteps + statusHeight + gapTitleCode + titleHeight + codeSide;
    CGFloat slack = floorf((availableHeight - totalContentHeight) * 0.5f);
    if (slack < 0.0f)
        slack = 0.0f;
    CGFloat titleY = topStart + slack;

    _titleLabel.frame = CGRectMake(contentX, titleY, contentWidth, titleHeight);
    CGFloat codeY = titleY + titleHeight + gapTitleCode;
    _codeContainerView.frame = CGRectMake(floorf((width - codeSide) * 0.5f), codeY, codeSide, codeSide);
    _codeImageView.frame = CGRectInset(_codeContainerView.bounds, 8.0f, 8.0f);
    _activityIndicator.center = CGPointMake(codeSide * 0.5f, codeSide * 0.5f);

    CGFloat statusY = codeY + codeSide;
    _statusLabel.frame = CGRectMake(contentX, statusY, contentWidth, statusHeight);

    CGFloat stepY = statusY + statusHeight + gapStatusSteps;
    for (NSUInteger index = 0; index < _stepLabels.count; index++)
    {
        UILabel *badge = _stepBadgeViews[index];
        UILabel *label = _stepLabels[index];
        CGFloat stepHeight = [stepHeights[index] doubleValue];
        badge.frame = CGRectMake(contentX, stepY, 20.0f, 20.0f);
        label.frame = CGRectMake(contentX + 30.0f, stepY + (stepHeight > 20.0f ? 0.0f : 1.0f), contentWidth - 30.0f, stepHeight);
        stepY += stepSpacing + stepHeight;
    }

    if (_token != nil)
    {
        UIImage *image = _codeImageView.image;
        if (image == nil || floorf(image.size.width) != codeSide)
            [self renderToken:_token animated:false];
    }
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];
    [self layoutViews];
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)interfaceOrientation duration:(NSTimeInterval)duration
{
    [super willAnimateRotationToInterfaceOrientation:interfaceOrientation duration:duration];
    [self layoutViews];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self updateCancelAddingAccountButton];
    [self layoutViews];
}

- (void)updateCancelAddingAccountButton
{
    bool canCancel = false;
    if (self.navigationController.viewControllers.firstObject == self)
        canCancel = [[TGAccountSwitcher instance] canCancelAddingAccount];

    if (canCancel)
    {
        if (self.navigationItem.leftBarButtonItem != nil)
            return;
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:[TGAccountSwitcherPanel cancelAddingAccountButtonWithTarget:self action:@selector(cancelAddingAccountPressed)]];
    }
    else
    {
        self.navigationItem.leftBarButtonItem = nil;
    }
}

- (void)cancelAddingAccountPressed
{
    [[TGAccountSwitcher instance] cancelAddingAccount];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    [self layoutViews];
    TGIOS6SetQRLoginFlowActive(true);
    if (_passwordControllerPresented)
        _passwordControllerPresented = false;
    [self refreshLoginToken];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];
    [_refreshTimer invalidate];
    _refreshTimer = nil;
    if (_requestToken != nil)
    {
        [TGTelegraphInstance cancelRequestByToken:_requestToken softCancel:true];
        _requestToken = nil;
    }
    _requestInProgress = false;
}

- (void)renderToken:(NSData *)token animated:(bool)animated
{
    if (_codeImageView == nil || _codeImageView.bounds.size.width < 1.0f)
        return;

    CGFloat side = _codeImageView.bounds.size.width;
    NSString *payload = [@"tg://login?token=" stringByAppendingString:TGLoginQRBase64UrlString(token)];
    UIColor *foregroundColor = [[UIColor alloc] initWithRed:0.0f green:0.0f blue:0.0f alpha:1.0f];
    UIImage *image = [TGQRCodeImage imageWithString:payload side:side foregroundColor:foregroundColor backgroundColor:[UIColor whiteColor] icon:[TGQRCodeImage applicationIcon]];
    if (image == nil)
        return;

    [_activityIndicator stopAnimating];
    if (animated)
    {
        if (_codeImageView.image != nil)
        {
            UIImageView *oldImageView = [[UIImageView alloc] initWithImage:_codeImageView.image];
            oldImageView.frame = _codeImageView.frame;
            [_codeContainerView addSubview:oldImageView];
            _codeImageView.image = image;
            _codeImageView.alpha = 1.0f;
            [UIView animateWithDuration:0.25 animations:^
            {
                oldImageView.alpha = 0.0f;
            } completion:^(__unused BOOL finished)
            {
                [oldImageView removeFromSuperview];
            }];
        }
        else
        {
            _codeImageView.image = image;
            [UIView animateWithDuration:0.25 animations:^
            {
                self->_codeImageView.alpha = 1.0f;
            }];
        }
    }
    else
    {
        _codeImageView.image = image;
        _codeImageView.alpha = 1.0f;
    }
}

- (void)setStatusText:(NSString *)text
{
    _statusLabel.text = text;
    if (_codeImageView.image == nil && text.length != 0)
        [_activityIndicator startAnimating];
}

- (void)scheduleRefreshAtExpires:(int)expires
{
    [_refreshTimer invalidate];
    NSTimeInterval delay = 20.0;
    if (expires >= 1)
        delay = (double)expires - OGRemoteClockTime() - 3.0;
    if (delay > 25.0)
        delay = 25.0;
    if (delay < 5.0)
        delay = 5.0;
    _refreshTimer = [NSTimer scheduledTimerWithTimeInterval:delay target:self selector:@selector(refreshTimerFired) userInfo:nil repeats:false];
}

- (void)refreshTimerFired
{
    _refreshTimer = nil;
    [self refreshLoginToken];
}

- (void)refreshLoginToken
{
    if (![self isViewLoaded] || self.view.window == nil)
        return;
    if (_requestInProgress)
    {
        _refreshPending = true;
        return;
    }
    _requestInProgress = true;
    _refreshPending = false;
    if (_token == nil)
        [self setStatusText:TGLocalized(@"Login.QRLoading")];

    __weak TGLoginQRController *weakSelf = self;
    _requestToken = [TGTelegraphInstance doExportLoginTokenWithCompletion:^(NSData *token, int32_t expires, bool authorized, NSString *errorText)
    {
        TGDispatchOnMainThread(^
        {
            TGLoginQRController *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf completeRequestWithToken:token expires:expires authorized:authorized errorText:errorText];
        });
    }];
}

- (void)completeRequestWithToken:(NSData *)token expires:(int)expires authorized:(bool)authorized errorText:(NSString *)errorText
{
    _requestToken = nil;
    _requestInProgress = false;

    if (authorized)
    {
        TGIOS6SetQRLoginFlowActive(false);
        [_refreshTimer invalidate];
        _refreshTimer = nil;
        [self setStatusText:TGLocalized(@"Login.QRAuthorized")];
        [TGAppDelegateInstance presentMainController];
        return;
    }

    if (token.length != 0)
    {
        bool sameToken = [_token isEqualToData:token];
        _token = token;
        if (!sameToken)
            [self renderToken:_token animated:true];
        [self setStatusText:@""];
        [self scheduleRefreshAtExpires:expires];
    }
    else if ([errorText hasPrefix:@"SESSION_PASSWORD_NEEDED"])
    {
        [_refreshTimer invalidate];
        _refreshTimer = nil;
        _refreshPending = false;
        [self setStatusText:@""];
        if (!_passwordControllerPresented)
        {
            _passwordControllerPresented = true;
            [self.navigationController pushViewController:[[TGLoginPasswordController alloc] initForQrLogin] animated:true];
        }
        return;
    }
    else if ([errorText isEqualToString:@"AUTH_RESTART"])
    {
        [self setStatusText:TGLocalized(@"Login.QRLoading")];
        [_refreshTimer invalidate];
        _refreshTimer = [NSTimer scheduledTimerWithTimeInterval:2.0 target:self selector:@selector(refreshTimerFired) userInfo:nil repeats:false];
    }
    else
    {
        [self setStatusText:TGLocalized(@"Login.QRError")];
        [self scheduleRefreshAtExpires:0];
    }

    if (_refreshPending)
    {
        _refreshPending = false;
        [self refreshLoginToken];
    }
}

- (void)onegramCoreButtonPressed
{
    [TGOnegramCoreController presentFromViewController:self];
}

- (void)onegramCoreStateChanged:(NSNotification *)__unused notification
{
    [TGOnegramCoreController updateLockButton:_onegramCoreButton];
}

- (void)phoneButtonPressed
{
    TGIOS6SetQRLoginFlowActive(false);
    [self.navigationController pushViewController:[[TGLoginPhoneController alloc] init] animated:true];
}

@end
