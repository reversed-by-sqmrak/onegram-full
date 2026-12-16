#import "TGOnegramWelcomeController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGModernButton.h"

#import "../OnegramPlatform/OGPlatformUIKit.h"
#import "TGAppDelegate.h"
#import "TGAppearanceController.h"
#import "TGDefaultPresentationPallete.h"
#import "TGDatabase.h"
#import "TGInterfaceManager.h"
#import "TGMainTabsController.h"
#import "TGNightBluePresentationPallete.h"
#import "TGNightPresentationPallete.h"
#import "TGOnegramBubblesSettingsController.h"
#import "TGOnegramSettings.h"
#import "TGOnegramWelcomeToggleView.h"
#import "TGPresentation.h"
#import "TGRootController.h"
#import "TGTelegraph.h"

static bool TGOnegramWelcomeDefaultSnow(void)
{
    NSInteger value = [TGOnegramSettings integerForKey:TGOnegramSettingAppearanceSnowfall];
    if (value >= 0)
        return value != 0;
    NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSGregorianCalendar];
    NSDateComponents *components = [calendar components:NSMonthCalendarUnit fromDate:[NSDate date]];
    NSInteger month = components.month;
    return month == 12 || month == 1 || month == 2;
}

static bool TGOnegramWelcomeSnowAvailableForPallete(TGPresentationPallete *pallete)
{
    CGColorRef color = pallete.navigationTitleColor.CGColor;
    if (color == NULL)
        return false;
    const CGFloat *components = CGColorGetComponents(color);
    size_t componentCount = CGColorGetNumberOfComponents(color);
    if (components == NULL || componentCount < 2)
        return false;
    CGFloat red = components[0];
    CGFloat green = red;
    CGFloat blue = red;
    CGFloat alpha = components[1];
    if (componentCount >= 4)
    {
        green = components[1];
        blue = components[2];
        alpha = components[3];
    }
    if (alpha <= 0.5f)
        return false;
    return red * 0.299f + green * 0.587f + blue * 0.114f >= 0.5f;
}

@implementation TGOnegramWelcomeController
{
    __weak UIWindow *_previewWindow;
    void (^_completion)(void);
    NSArray *_steps;
    unsigned int _stepIndex;
    NSMutableSet *_answeredSteps;
    bool _presented;
    bool _finished;
    CGRect _previewFrame;
    CAShapeLayer *_backgroundLayer;
    CAShapeLayer *_borderLayer;
    TGModernButton *_backButton;
    TGModernButton *_skipButton;
    UIView *_dotsView;
    UIButton *_nextButton;
    UIView *_optionsContainerView;
    NSArray *_optionButtons;
    NSArray *_optionValues;
    int _checkedOption;
    NSArray *_shadeButtons;
    TGOnegramWelcomeToggleView *_snowToggle;
    TGOnegramWelcomeToggleView *_linesToggle;
}

- (instancetype)initWithPreviewWindow:(UIWindow *)previewWindow completion:(void (^)(void))completion
{
    self = [super init];
    if (self != nil)
    {
        _previewWindow = previewWindow;
        _completion = [completion copy];
        _answeredSteps = [[NSMutableSet alloc] init];
        _checkedOption = -1;
        [self setWantsFullScreenLayout:true];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applicationDidBecomeActive) name:UIApplicationDidBecomeActiveNotification object:nil];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self name:UIApplicationDidBecomeActiveNotification object:nil];
}

- (void)applicationDidBecomeActive
{
    if (_presented && !_finished)
        [self applyPreviewTransformAnimated:false];
}

- (TGPresentationPallete *)pallete
{
    return [TGPresentation current].pallete;
}

- (void)loadView
{
    [super loadView];

    self.view.backgroundColor = [UIColor clearColor];
    self.view.opaque = false;

    _backgroundLayer = [CAShapeLayer layer];
    _backgroundLayer.fillRule = kCAFillRuleEvenOdd;
    [self.view.layer addSublayer:_backgroundLayer];

    _borderLayer = [CAShapeLayer layer];
    _borderLayer.fillColor = [UIColor clearColor].CGColor;
    _borderLayer.lineWidth = 1.0f;
    [self.view.layer addSublayer:_borderLayer];

    _backButton = [[TGModernButton alloc] init];
    _backButton.modernHighlight = true;
    _backButton.titleLabel.font = TGSystemFontOfSize(17.0f);
    _backButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [_backButton setTitle:TGLocalized(@"Common.Back") forState:UIControlStateNormal];
    [_backButton addTarget:self action:@selector(backPressed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_backButton];

    _skipButton = [[TGModernButton alloc] init];
    _skipButton.modernHighlight = true;
    _skipButton.titleLabel.font = TGSystemFontOfSize(17.0f);
    _skipButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;
    [_skipButton setTitle:TGLocalized(@"OnegramWelcome.Skip") forState:UIControlStateNormal];
    [_skipButton addTarget:self action:@selector(skipPressed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_skipButton];

    _dotsView = [[UIView alloc] init];
    _dotsView.userInteractionEnabled = false;
    [self.view addSubview:_dotsView];

    _nextButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _nextButton.layer.cornerRadius = 8.0f;
    _nextButton.layer.masksToBounds = true;
    _nextButton.titleLabel.font = TGMediumSystemFontOfSize(18.0f);
    _nextButton.showsTouchWhenHighlighted = OGPlatformControlAnimationsEnabled();
    [_nextButton addTarget:self action:@selector(nextPressed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_nextButton];

    _optionsContainerView = [[UIView alloc] init];
    _optionsContainerView.layer.cornerRadius = 10.0f;
    [self.view addSubview:_optionsContainerView];

    UISwipeGestureRecognizer *leftRecognizer = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swipeLeft)];
    leftRecognizer.direction = UISwipeGestureRecognizerDirectionLeft;
    [self.view addGestureRecognizer:leftRecognizer];

    UISwipeGestureRecognizer *rightRecognizer = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swipeRight)];
    rightRecognizer.direction = UISwipeGestureRecognizerDirectionRight;
    [self.view addGestureRecognizer:rightRecognizer];

    self.view.alpha = 0.0f;
    [self showStepAtIndex:0];
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];
    [self layoutViews];
    if (_presented && !_finished)
        [self applyPreviewTransformAnimated:false];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (!_presented)
    {
        _presented = true;
        [self layoutViews];
        [self applyPreviewTransformAnimated:true];
        [UIView animateWithDuration:0.4 delay:0.0 options:0 animations:^
        {
            self.view.alpha = 1.0f;
        } completion:nil];
    }
}

- (NSArray *)currentSteps
{
    NSMutableArray *steps = [[NSMutableArray alloc] initWithObjects:@0, @1, nil];
    if ([TGPresentation interfaceStyle] == TGInterfaceStyleModern)
        [steps addObject:@2];
    [steps addObject:@3];
    return steps;
}

- (int)currentStep
{
    return [_steps[_stepIndex] intValue];
}

- (bool)currentStepAnswered
{
    return [_answeredSteps containsObject:_steps[_stepIndex]];
}

- (bool)shapesAreBubbles
{
    return [TGPresentation interfaceStyle] == TGInterfaceStyleModern;
}

- (NSArray *)themeClasses
{
    if ([TGPresentation interfaceStyle] == 2)
        return @[[TGDefaultPresentationPallete class], [TGNightPresentationPallete class]];
    return @[[TGDefaultPresentationPallete class], [TGNightBluePresentationPallete class], [TGNightPresentationPallete class]];
}

- (void)optionsForStep:(int)step values:(id *)values titles:(id *)titles
{
    switch (step)
    {
        case 0:
            *values = @[@0, @1, @2];
            *titles = @[
                TGLocalized(@"Appearance.InterfaceStyleModern"),
                TGLocalized(@"Appearance.InterfaceStyleClassic"),
                TGLocalized(@"Appearance.InterfaceStyleFekla")
            ];
            break;
        case 1:
            *values = [self themeClasses];
            if ([TGPresentation interfaceStyle] == 2)
                *titles = @[TGLocalized(@"Appearance.ThemeWhite"), TGLocalized(@"Appearance.ThemeBlack")];
            else
                *titles = @[TGLocalized(@"Appearance.ThemeDayClassic"), TGLocalized(@"Appearance.ThemeNightBlue"), TGLocalized(@"Appearance.ThemeNight")];
            break;
        case 2:
            *values = @[@0, @1];
            *titles = @[TGLocalized(@"OnegramWelcome.ProfileClassic"), TGLocalized(@"OnegramSettings.ModernInterface")];
            break;
        case 3:
            if ([self shapesAreBubbles])
            {
                *values = @[@3, @9, @(-1)];
                *titles = @[TGLocalized(@"OnegramWelcome.ShapeSharp"), TGLocalized(@"OnegramWelcome.ShapeSoft"), TGLocalized(@"OnegramWelcome.ShapeRound")];
            }
            else
            {
                *values = @[@0, @(-1), @100];
                *titles = @[TGLocalized(@"OnegramWelcome.ShapeSquare"), TGLocalized(@"OnegramWelcome.ShapeStandard"), TGLocalized(@"OnegramWelcome.ShapeRound")];
            }
            break;
        default:
            break;
    }
}

- (int)appliedOptionIndexForStep:(int)step values:(NSArray *)values
{
    for (NSUInteger index = 0; index < values.count; index++)
    {
        id value = values[index];
        bool matches = false;
        switch (step)
        {
            case 0:
                matches = [TGPresentation interfaceStyle] == [value intValue];
                break;
            case 1:
                matches = [[self pallete] isMemberOfClass:value];
                break;
            case 2:
                matches = [TGOnegramSettings boolForKey:TGOnegramSettingInterfaceModern] == [value boolValue];
                break;
            case 3:
            {
                NSString *key = [self shapesAreBubbles] ? TGOnegramSettingMessagesBubbleRadius : TGOnegramSettingAppearanceAvatarRoundness;
                matches = [TGOnegramSettings integerForKey:key] == [value integerValue];
                break;
            }
            default:
                break;
        }
        if (matches)
            return (int)index;
    }
    return -1;
}

- (void)showStepAtIndex:(NSUInteger)stepIndex
{
    _steps = [self currentSteps];
    NSUInteger index = stepIndex;
    if (index >= _steps.count)
        index = _steps.count - 1;
    _stepIndex = (unsigned int)index;
    [self reloadStep];
    [self showPreviewScreen];
}

- (void)reloadStep
{
    int step = [self currentStep];
    TGPresentationPallete *pallete = [self pallete];

    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _backgroundLayer.fillColor = pallete.backgroundColor.CGColor;
    _borderLayer.strokeColor = [pallete.textColor colorWithAlphaComponent:0.2f].CGColor;
    [CATransaction commit];

    [_backButton setTitleColor:pallete.accentColor forState:UIControlStateNormal];
    [_skipButton setTitleColor:pallete.accentColor forState:UIControlStateNormal];
    _optionsContainerView.backgroundColor = [pallete.textColor colorWithAlphaComponent:0.07f];
    _nextButton.backgroundColor = pallete.accentColor;
    [_nextButton setTitleColor:pallete.accentContrastColor forState:UIControlStateNormal];

    for (UIView *view in _optionButtons)
        [view removeFromSuperview];
    for (UIView *view in _shadeButtons)
        [view removeFromSuperview];
    [_snowToggle removeFromSuperview];
    [_linesToggle removeFromSuperview];
    _shadeButtons = nil;
    _snowToggle = nil;
    _linesToggle = nil;

    id values = nil;
    id titles = nil;
    [self optionsForStep:step values:&values titles:&titles];
    _optionValues = values;

    _checkedOption = [self currentStepAnswered] ? [self appliedOptionIndexForStep:step values:_optionValues] : -1;

    NSMutableArray *optionButtons = [[NSMutableArray alloc] init];
    for (NSUInteger index = 0; index < [titles count]; index++)
    {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = (NSInteger)index;
        button.layer.cornerRadius = 8.0f;
        bool checked = (NSInteger)index == _checkedOption;
        button.backgroundColor = checked ? pallete.accentColor : [UIColor clearColor];
        button.titleLabel.numberOfLines = 2;
        button.titleLabel.textAlignment = NSTextAlignmentCenter;
        button.titleLabel.lineBreakMode = NSLineBreakByWordWrapping;
        button.contentEdgeInsets = UIEdgeInsetsZero;
        [button setTitle:titles[index] forState:UIControlStateNormal];
        UIColor *normalColor = checked ? pallete.accentContrastColor : pallete.textColor;
        [button setTitleColor:normalColor forState:UIControlStateNormal];
        [button setTitleColor:[normalColor colorWithAlphaComponent:0.5f] forState:UIControlStateHighlighted];
        button.accessibilityTraits = UIAccessibilityTraitButton | (checked ? UIAccessibilityTraitSelected : 0);
        [button addTarget:self action:@selector(optionPressed:) forControlEvents:UIControlEventTouchUpInside];
        [_optionsContainerView addSubview:button];
        [optionButtons addObject:button];
    }
    _optionButtons = optionButtons;

    if (step == 1 && [self nightShadesAvailable])
    {
        NSInteger selectedTone = [TGOnegramSettings integerForKey:TGOnegramSettingAppearanceNightSurface];
        NSMutableArray *shadeButtons = [[NSMutableArray alloc] init];
        NSUInteger toneCount = [TGNightPresentationPallete surfaceToneCount];
        for (NSUInteger tone = 0; tone < toneCount; tone++)
        {
            UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
            button.tag = (NSInteger)tone;
            uint32_t color = [TGNightPresentationPallete surfaceColorForTone:tone];
            button.backgroundColor = [UIColor colorWithRed:(CGFloat)((color >> 16) & 0xff) / 255.0f green:(CGFloat)((color >> 8) & 0xff) / 255.0f blue:(CGFloat)(color & 0xff) / 255.0f alpha:1.0f];
            button.layer.cornerRadius = 14.0f;
            bool selected = selectedTone == (NSInteger)tone;
            button.layer.borderWidth = selected ? 2.0f : 1.0f;
            button.layer.borderColor = (selected ? pallete.accentColor : [pallete.textColor colorWithAlphaComponent:0.3f]).CGColor;
            button.accessibilityLabel = TGLocalized([[NSString alloc] initWithFormat:@"OnegramAppearance.NightSurface.%d", (int)tone]);
            [button addTarget:self action:@selector(shadePressed:) forControlEvents:UIControlEventTouchUpInside];
            [self.view addSubview:button];
            [shadeButtons addObject:button];
        }
        _shadeButtons = shadeButtons;
    }

    if (step != 0)
    {
        _snowToggle = [[TGOnegramWelcomeToggleView alloc] initWithIcon:0 title:TGLocalized(@"OnegramWelcome.Snow") pallete:pallete];
        [_snowToggle setDisabledCaption:TGLocalized(@"OnegramWelcome.SnowDarkOnly")];
        [_snowToggle setOn:TGOnegramWelcomeDefaultSnow() animated:false];
        [_snowToggle setEnabled:[self snowAvailable] animated:false];
        [_snowToggle addTarget:self action:@selector(snowTogglePressed) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:_snowToggle];

        if ([self pureBlackApplied])
        {
            _linesToggle = [[TGOnegramWelcomeToggleView alloc] initWithIcon:1 title:TGLocalized(@"OnegramWelcome.Lines") pallete:pallete];
            [_linesToggle setOn:[TGOnegramSettings boolForKey:TGOnegramSettingAppearanceSeparators] animated:false];
            [_linesToggle addTarget:self action:@selector(linesTogglePressed) forControlEvents:UIControlEventTouchUpInside];
            [self.view addSubview:_linesToggle];
        }
    }

    bool lastStep = (NSUInteger)(_stepIndex + 1) == _steps.count;
    [_nextButton setTitle:TGLocalized(lastStep ? @"Tour.StartButton" : @"Common.Next") forState:UIControlStateNormal];
    bool answered = [self currentStepAnswered];
    _nextButton.enabled = answered;
    _nextButton.alpha = answered ? 1.0f : 0.4f;
    _backButton.hidden = _stepIndex == 0;

    [self updateDots];
    [self layoutViews];
}

- (bool)nightPalleteApplied
{
    return [[self pallete] isMemberOfClass:[TGNightPresentationPallete class]];
}

- (bool)nightShadesAvailable
{
    if ([TGPresentation interfaceStyle] == 2)
        return false;
    return [self nightPalleteApplied] && [_answeredSteps containsObject:@1];
}

- (bool)pureBlackApplied
{
    NSInteger tone = [TGOnegramSettings integerForKey:TGOnegramSettingAppearanceNightSurface];
    if ([self nightShadesAvailable] && tone >= 0)
        return [TGNightPresentationPallete surfaceColorForTone:(NSUInteger)tone] == 0;
    return false;
}

- (bool)snowAvailable
{
    return [_answeredSteps containsObject:@1] && TGOnegramWelcomeSnowAvailableForPallete([self pallete]);
}

- (void)updateDots
{
    for (UIView *view in [_dotsView.subviews copy])
        [view removeFromSuperview];

    TGPresentationPallete *pallete = [self pallete];
    for (NSUInteger index = 0; index < _steps.count; index++)
    {
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake((CGFloat)index * 15.0f, 0.0f, 7.0f, 7.0f)];
        dot.layer.cornerRadius = 3.5f;
        dot.backgroundColor = index == _stepIndex ? pallete.accentColor : [pallete.textColor colorWithAlphaComponent:0.2f];
        [_dotsView addSubview:dot];
    }
    _dotsView.bounds = CGRectMake(0.0f, 0.0f, (CGFloat)_steps.count * 15.0f - 8.0f, 7.0f);
}

- (void)layoutViews
{
    if (![self isViewLoaded])
        return;

    CGRect bounds = self.view.bounds;
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;
    bool compact = height <= 480.0f;

    CGFloat contentWidth = MIN(width - (compact ? 32.0f : 40.0f), 420.0f);
    CGFloat contentX = floorf((width - contentWidth) * 0.5f);

    _backButton.frame = CGRectMake(contentX, 20.0f, 100.0f, 44.0f);
    _skipButton.frame = CGRectMake(contentX + contentWidth - 120.0f, 20.0f, 120.0f, 44.0f);
    _dotsView.center = CGPointMake(floorf(width * 0.5f), 42.0f);

    CGFloat bottomInset = compact ? 12.0f : 20.0f;
    _nextButton.frame = CGRectMake(contentX, height - bottomInset - 46.0f, contentWidth, 46.0f);
    CGFloat optionsMargin = compact ? 8.0f : 12.0f;
    CGFloat optionsY = CGRectGetMinY(_nextButton.frame) - optionsMargin - 44.0f;
    _optionsContainerView.frame = CGRectMake(contentX, optionsY, contentWidth, 44.0f);

    NSUInteger optionCount = _optionButtons.count;
    if (optionCount != 0)
    {
        NSMutableArray *titles = [[NSMutableArray alloc] init];
        for (UIButton *button in _optionButtons)
            [titles addObject:[button titleForState:UIControlStateNormal] ?: @""];

        CGFloat buttonWidth = (contentWidth - 6.0f) / (CGFloat)optionCount;
        CGFloat maxTextWidth = buttonWidth - 10.0f;
        CGFloat fontSize = 14.0f;
        bool fits = false;
        while (fontSize > 9.0f && !fits)
        {
            UIFont *font = TGMediumSystemFontOfSize(fontSize);
            fits = true;
            for (NSString *title in titles)
            {
                for (NSString *word in [title componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]])
                {
                    if ([word sizeWithFont:font].width > maxTextWidth)
                    {
                        fits = false;
                        break;
                    }
                }
                if (!fits)
                    break;
                CGSize size = [title sizeWithFont:font constrainedToSize:CGSizeMake(maxTextWidth, CGFLOAT_MAX) lineBreakMode:NSLineBreakByWordWrapping];
                if (size.height > 34.0f)
                {
                    fits = false;
                    break;
                }
            }
            if (!fits)
                fontSize -= 0.5f;
        }

        for (NSUInteger index = 0; index < optionCount; index++)
        {
            UIButton *button = _optionButtons[index];
            button.titleLabel.font = ((NSInteger)index == _checkedOption) ? TGMediumSystemFontOfSize(fontSize) : TGSystemFontOfSize(fontSize);
            button.frame = CGRectMake(floorf(buttonWidth * (CGFloat)index) + 3.0f, 3.0f, floorf(buttonWidth), 38.0f);
        }
    }

    CGFloat horizontalMargin = compact ? 2.0f : 6.0f;
    CGFloat maxPreviewWidth = width - 108.0f;
    CGFloat previewAreaTop = horizontalMargin + 64.0f;
    CGFloat previewAreaBottom = optionsY - optionsMargin;
    CGSize previewContentSize = [self previewContentSize];
    CGFloat scale = 1.0f;
    if (previewContentSize.width > 0.0f && previewContentSize.height > 0.0f)
        scale = MIN(maxPreviewWidth / previewContentSize.width, (previewAreaBottom - previewAreaTop) / previewContentSize.height);
    if (scale > 1.0f)
        scale = 1.0f;
    if (scale < 0.2f)
        scale = 0.2f;

    CGFloat previewHeight = floorf(previewContentSize.height * scale);
    CGFloat previewWidth = floorf(previewContentSize.width * scale);
    CGFloat previewY = previewAreaTop + MAX(0.0f, floorf((previewAreaBottom - previewAreaTop - previewHeight) * 0.5f));
    _previewFrame = CGRectMake(floorf((width - previewWidth) * 0.5f), previewY, previewWidth, previewHeight);

    UIBezierPath *roundedPath = [UIBezierPath bezierPathWithRoundedRect:_previewFrame cornerRadius:10.0f];
    UIBezierPath *backgroundPath = [UIBezierPath bezierPathWithRect:bounds];
    [backgroundPath appendPath:roundedPath];

    [CATransaction begin];
    [CATransaction setDisableActions:true];
    _backgroundLayer.frame = bounds;
    _backgroundLayer.path = backgroundPath.CGPath;
    _borderLayer.frame = bounds;
    _borderLayer.path = roundedPath.CGPath;
    [CATransaction commit];

    CGFloat snowY = floorf(CGRectGetMidY(_previewFrame) - 29.0f);
    CGFloat snowX = CGRectGetMinX(_previewFrame) - 4.0f - 44.0f;
    if (snowX < 6.0f)
        snowX = 6.0f;
    _snowToggle.frame = CGRectMake(snowX, snowY, 44.0f, 58.0f);
    [self layoutRightColumnWithWidth:width];
}

- (void)layoutRightColumnWithWidth:(CGFloat)width
{
    CGFloat rightX = MIN(CGRectGetMaxX(_previewFrame) + 4.0f, width - 50.0f);
    NSUInteger shadeCount = _shadeButtons.count;
    CGFloat linesHeight = _linesToggle != nil ? 58.0f : 0.0f;
    CGFloat shadeGap = shadeCount != 0 ? 14.0f : 0.0f;
    CGFloat spacing = 10.0f;
    if (shadeCount >= 2)
    {
        CGFloat available = _previewFrame.size.height - linesHeight - shadeGap;
        CGFloat candidate = floorf((available - (CGFloat)shadeCount * 28.0f) / (CGFloat)(shadeCount - 1));
        spacing = MIN(10.0f, candidate);
        if (spacing < 4.0f)
            spacing = 4.0f;
    }
    CGFloat shadeTotal = shadeCount != 0 ? ((CGFloat)shadeCount * 28.0f + (CGFloat)(shadeCount - 1) * spacing) : 0.0f;
    CGFloat startY = floorf(CGRectGetMidY(_previewFrame) - (linesHeight + shadeGap + shadeTotal) * 0.5f);
    CGFloat currentY = startY;
    if (shadeCount != 0)
    {
        CGFloat shadeX = rightX + 8.0f;
        for (NSUInteger index = 0; index < shadeCount; index++)
        {
            UIButton *button = _shadeButtons[index];
            button.frame = CGRectMake(shadeX, currentY, 28.0f, 28.0f);
            currentY += 28.0f + (index + 1 < shadeCount ? spacing : 0.0f);
        }
    }
    _linesToggle.frame = CGRectMake(rightX, currentY + shadeGap, 44.0f, 58.0f);
}

- (CGRect)previewContentRect
{
    UIWindow *previewWindow = _previewWindow;
    if (previewWindow == nil)
        return CGRectZero;
    CGRect windowBounds = previewWindow.bounds;
    UIApplication *application = [UIApplication sharedApplication];
    if (iosMajorVersion() > 6 || application.isStatusBarHidden)
        return windowBounds;

    CGRect statusBarFrame = application.statusBarFrame;
    CGRect intersection = CGRectIntersection(statusBarFrame, windowBounds);
    if (CGRectIsEmpty(intersection))
        return windowBounds;

    CGRectEdge edge;
    CGFloat strip;
    if (intersection.size.width < intersection.size.height)
    {
        edge = CGRectMaxXEdge;
        if (CGRectGetMinX(intersection) <= CGRectGetMinX(windowBounds))
            edge = CGRectMinXEdge;
        strip = intersection.size.width;
    }
    else
    {
        edge = CGRectMaxYEdge;
        if (CGRectGetMinY(intersection) <= CGRectGetMinY(windowBounds))
            edge = CGRectMinYEdge;
        strip = intersection.size.height;
    }
    CGRect slice;
    CGRect remainder;
    CGRectDivide(windowBounds, &slice, &remainder, strip, edge);
    return remainder;
}

- (CGSize)previewContentSize
{
    CGRect rect = [self previewContentRect];
    rect = [self.view convertRect:rect fromView:_previewWindow];
    if (rect.size.width >= 1.0f && rect.size.height >= 1.0f)
        return rect.size;
    return self.view.bounds.size;
}

- (void)presentPreviewTransform:(CATransform3D)transform animated:(bool)animated persistent:(bool)persistent
{
    CALayer *layer = _previewWindow.layer;
    if (layer == nil)
        return;

    CABasicAnimation *existing = (CABasicAnimation *)[layer animationForKey:@"onegramWelcomePreview"];
    if (persistent && !animated && existing != nil && [existing.toValue isKindOfClass:[NSValue class]] && CATransform3DEqualToTransform([existing.toValue CATransform3DValue], transform))
        return;

    CATransform3D fromTransform = layer.sublayerTransform;
    CALayer *presentationLayer = layer.presentationLayer;
    if (existing != nil && presentationLayer != nil)
        fromTransform = presentationLayer.sublayerTransform;

    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"sublayerTransform"];
    animation.fromValue = [NSValue valueWithCATransform3D:fromTransform];
    animation.toValue = [NSValue valueWithCATransform3D:transform];
    animation.duration = 0.4f;
    animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    animation.fillMode = kCAFillModeForwards;
    animation.removedOnCompletion = !persistent;
    [layer addAnimation:animation forKey:@"onegramWelcomePreview"];
}

- (void)applyPreviewTransformAnimated:(bool)animated
{
    UIWindow *previewWindow = _previewWindow;
    if (previewWindow == nil)
        return;

    CGRect contentRect = [self previewContentRect];
    if (CGRectIsEmpty(contentRect) || CGRectIsEmpty(_previewFrame))
        return;

    CGRect previewFrameInWindow = [self.view convertRect:_previewFrame toView:nil];
    CGFloat contentSide = MAX(contentRect.size.width, contentRect.size.height);
    CGFloat previewSide = MAX(previewFrameInWindow.size.width, previewFrameInWindow.size.height);
    if (contentSide <= 0.0f)
        return;
    CGFloat scale = previewSide / contentSide;

    CGRect windowBounds = previewWindow.bounds;
    CGPoint windowCenter = CGPointMake(CGRectGetMidX(windowBounds), CGRectGetMidY(windowBounds));
    CGPoint previewCenter = CGPointMake(CGRectGetMidX(previewFrameInWindow), CGRectGetMidY(previewFrameInWindow));
    CGPoint contentCenter = CGPointMake(CGRectGetMidX(contentRect), CGRectGetMidY(contentRect));

    CATransform3D scaleTransform = CATransform3DMakeScale(scale, scale, 1.0f);
    CATransform3D translationTransform = CATransform3DMakeTranslation((previewCenter.x - windowCenter.x) - scale * (contentCenter.x - windowCenter.x), (previewCenter.y - windowCenter.y) - scale * (contentCenter.y - windowCenter.y), 0.0f);
    CATransform3D transform = CATransform3DConcat(scaleTransform, translationTransform);
    [self presentPreviewTransform:transform animated:animated persistent:true];
}

- (void)showPreviewScreen
{
    TGRootController *rootController = TGAppDelegateInstance.rootController;
    TGMainTabsController *mainTabsController = rootController.mainTabsController;
    if (mainTabsController == nil)
        return;

    int step = _finished ? -1 : [self currentStep];
    UINavigationController *navigationController = mainTabsController.navigationController;
    NSArray *viewControllers = navigationController.viewControllers;
    if (viewControllers.count > 1 && ![viewControllers containsObject:mainTabsController])
        [navigationController popToViewController:mainTabsController animated:false];

    NSUInteger selectedIndex = TGMainTabsChatsLogicalIndex;
    if (step == 2)
    {
        selectedIndex = TGMainTabsSettingsLogicalIndex;
        if ([mainTabsController modernTabsEnabled])
            selectedIndex = TGMainTabsProfileLogicalIndex;
    }
    if ([mainTabsController logicalSelectedIndex] != selectedIndex)
        [mainTabsController setSelectedIndex:selectedIndex];

    if (step == 3 && [self shapesAreBubbles] && !_finished)
    {
        int64_t userId = TGTelegraphInstance.clientUserId;
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:userId];
        if (conversation != nil && (conversation.text.length != 0 || conversation.media.count != 0))
        {
            [[TGInterfaceManager instance] navigateToConversationWithId:userId conversation:conversation animated:false];
        }
        else
        {
            [navigationController pushViewController:[[TGOnegramBubblesSettingsController alloc] init] animated:false];
        }
    }
}

- (void)optionPressed:(UIButton *)button
{
    [self selectOptionAtIndex:(unsigned int)button.tag];
}

- (void)selectOptionAtIndex:(unsigned int)index
{
    if (index >= _optionValues.count || _checkedOption == (int)index)
        return;

    int step = [self currentStep];
    id value = _optionValues[index];
    int appliedIndex = [self appliedOptionIndexForStep:step values:_optionValues];

    if (appliedIndex != (int)index)
    {
        switch (step)
        {
            case 0:
            {
                TGInterfaceStyle style = (TGInterfaceStyle)[value intValue];
                [TGAppDelegateInstance rebuildInterfaceApplyingChange:^
                {
                    [TGPresentation setInterfaceStyle:style];
                }];
                [_answeredSteps removeAllObjects];
                break;
            }
            case 1:
            {
                Class palleteClass = value;
                [TGAppDelegateInstance rebuildInterfaceApplyingChange:^
                {
                    TGPresentationPallete *pallete = [[palleteClass alloc] init];
                    SEL applySelector = NSSelectorFromString(@"applyPallete:");
                    if ([TGAppearanceController respondsToSelector:applySelector])
                    {
                        void (*applyPallete)(id, SEL, TGPresentationPallete *) = (void (*)(id, SEL, TGPresentationPallete *))[TGAppearanceController methodForSelector:applySelector];
                        applyPallete([TGAppearanceController class], applySelector, pallete);
                    }
                    else
                    {
                        [TGPresentation switchToPallete:pallete];
                    }
                }];
                break;
            }
            case 2:
                [TGOnegramSettings setBool:[value boolValue] forKey:TGOnegramSettingInterfaceModern];
                break;
            case 3:
            {
                NSString *key = [self shapesAreBubbles] ? TGOnegramSettingMessagesBubbleRadius : TGOnegramSettingAppearanceAvatarRoundness;
                [TGOnegramSettings setInteger:[value integerValue] forKey:key];
                break;
            }
            default:
                break;
        }
    }

    [_answeredSteps addObject:@(step)];
    _steps = [self currentSteps];
    if (_stepIndex >= _steps.count)
        _stepIndex = (unsigned int)(_steps.count - 1);
    [self reloadStep];
    if (appliedIndex != (int)index)
        [self showPreviewScreen];
}

- (void)swipeLeft
{
    [self shiftSelectionBy:1];
}

- (void)swipeRight
{
    [self shiftSelectionBy:-1];
}

- (void)shiftSelectionBy:(int)delta
{
    NSInteger count = (NSInteger)_optionValues.count;
    if (count == 0)
        return;
    NSInteger index;
    if (_checkedOption <= -1)
        index = delta > 0 ? 0 : count - 1;
    else
        index = _checkedOption + delta;
    if (index >= 0 && index < count)
        [self selectOptionAtIndex:(unsigned int)index];
}

- (void)shadePressed:(UIButton *)button
{
    NSInteger tone = button.tag;
    if (tone != [TGOnegramSettings integerForKey:TGOnegramSettingAppearanceNightSurface])
    {
        [TGOnegramSettings setInteger:tone forKey:TGOnegramSettingAppearanceNightSurface];
        [self reloadStep];
    }
}

- (void)snowTogglePressed
{
    if (![self snowAvailable])
        return;
    bool enabled = !TGOnegramWelcomeDefaultSnow();
    [TGOnegramSettings setInteger:enabled ? 1 : 0 forKey:TGOnegramSettingAppearanceSnowfall];
    [_snowToggle setOn:enabled animated:true];
}

- (void)linesTogglePressed
{
    bool enabled = ![TGOnegramSettings boolForKey:TGOnegramSettingAppearanceSeparators];
    [TGOnegramSettings setBool:enabled forKey:TGOnegramSettingAppearanceSeparators];
    [_linesToggle setOn:enabled animated:true];
}

- (void)nextPressed
{
    if (![self currentStepAnswered])
        return;
    if (_stepIndex + 1 >= _steps.count)
        [self finish];
    else
        [self showStepAtIndex:_stepIndex + 1];
}

- (void)backPressed
{
    if (_stepIndex != 0)
        [self showStepAtIndex:_stepIndex - 1];
}

- (void)skipPressed
{
    [self finish];
}

- (void)finish
{
    if (_finished)
        return;
    _finished = true;
    [self showPreviewScreen];
    self.view.userInteractionEnabled = false;

    void (^completion)(void) = _completion;
    dispatch_async(dispatch_get_main_queue(), ^
    {
        [self presentPreviewTransform:CATransform3DIdentity animated:true persistent:false];
        [UIView animateWithDuration:0.4 animations:^
        {
            self.view.alpha = 0.0f;
        } completion:^(__unused BOOL finished)
        {
            if (completion != nil)
                completion();
        }];
    });
}

@end
