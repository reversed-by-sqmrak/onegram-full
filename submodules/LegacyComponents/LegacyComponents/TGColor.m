#import "TGColor.h"

#include <pthread.h>

static pthread_mutex_t TGColorThemeLock = PTHREAD_MUTEX_INITIALIZER;
static UIColor *TGThemeAccentColor = nil;
static UIColor *TGThemeDestructiveAccentColor = nil;
static UIColor *TGThemeSelectionColor = nil;
static UIColor *TGThemeSeparatorColor = nil;

static UIColor *TGColorThemeValue(int index)
{
    UIColor *color = nil;
    pthread_mutex_lock(&TGColorThemeLock);
    switch (index)
    {
        case 0:
            color = TGThemeAccentColor;
            break;
        case 1:
            color = TGThemeDestructiveAccentColor;
            break;
        case 2:
            color = TGThemeSelectionColor;
            break;
        case 3:
            color = TGThemeSeparatorColor;
            break;
    }
    pthread_mutex_unlock(&TGColorThemeLock);
    return color;
}

void TGColorSetTheme(UIColor *accentColor, UIColor *destructiveColor, UIColor *selectionColor, UIColor *separatorColor)
{
    pthread_mutex_lock(&TGColorThemeLock);
    TGThemeAccentColor = accentColor;
    TGThemeDestructiveAccentColor = destructiveColor;
    TGThemeSelectionColor = selectionColor;
    TGThemeSeparatorColor = separatorColor;
    pthread_mutex_unlock(&TGColorThemeLock);
}

UIColor *TGColorWithHex(int hex)
{
    return [[UIColor alloc] initWithRed:(((hex >> 16) & 0xff) / 255.0f) green:(((hex >> 8) & 0xff) / 255.0f) blue:(((hex) & 0xff) / 255.0f) alpha:1.0f];
}

UIColor *TGColorWithHexAndAlpha(int hex, CGFloat alpha)
{
    return [[UIColor alloc] initWithRed:(((hex >> 16) & 0xff) / 255.0f) green:(((hex >> 8) & 0xff) / 255.0f) blue:(((hex) & 0xff) / 255.0f) alpha:alpha];
}

UIColor *TGAccentColor()
{
    UIColor *color = TGColorThemeValue(0);
    if (color != nil)
        return color;
    static UIColor *fallback = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        fallback = TGColorWithHex(0x007ee5);
    });
    return fallback;
}

UIColor *TGDestructiveAccentColor()
{
    UIColor *color = TGColorThemeValue(1);
    if (color != nil)
        return color;
    static UIColor *fallback = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        fallback = TGColorWithHex(0xff3b30);
    });
    return fallback;
}

UIColor *TGSelectionColor()
{
    UIColor *color = TGColorThemeValue(2);
    if (color != nil)
        return color;
    static UIColor *fallback = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        if ([[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad)
            fallback = TGColorWithHex(0xe4e4e4);
        else
            fallback = TGColorWithHex(0xd9d9d9);
    });
    return fallback;
}

UIColor *TGSeparatorColor()
{
    UIColor *color = TGColorThemeValue(3);
    if (color != nil)
        return color;
    static UIColor *fallback = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        fallback = TGColorWithHex(0xc8c7cc);
    });
    return fallback;
}
