#import "TGQRCodeImage.h"

#import "../OnegramPlugins/OGPlatformQRCodeMatrix.h"

FOUNDATION_EXPORT OGPlatformQRCodeMatrix *OGPlatformQRCodeEncode(NSString *text, int errorCorrectionLevel);

static void TGQRCodeAddRoundedRect(CGMutablePathRef path, CGRect rect, CGFloat radius)
{
    CGFloat minX = CGRectGetMinX(rect);
    CGFloat minY = CGRectGetMinY(rect);
    CGFloat maxX = CGRectGetMaxX(rect);
    CGFloat maxY = CGRectGetMaxY(rect);
    CGPathMoveToPoint(path, NULL, minX + radius, minY);
    CGPathAddLineToPoint(path, NULL, maxX - radius, minY);
    if (radius > 0.0f)
        CGPathAddArcToPoint(path, NULL, maxX, minY, maxX, minY + radius, radius);
    CGPathAddLineToPoint(path, NULL, maxX, maxY - radius);
    if (radius > 0.0f)
        CGPathAddArcToPoint(path, NULL, maxX, maxY, maxX - radius, maxY, radius);
    CGPathAddLineToPoint(path, NULL, minX + radius, maxY);
    if (radius > 0.0f)
        CGPathAddArcToPoint(path, NULL, minX, maxY, minX, maxY - radius, radius);
    CGPathAddLineToPoint(path, NULL, minX, minY + radius);
    if (radius > 0.0f)
        CGPathAddArcToPoint(path, NULL, minX, minY, minX + radius, minY, radius);
    CGPathCloseSubpath(path);
}

@implementation TGQRCodeImage

+ (UIImage *)applicationIcon
{
    static UIImage *icon = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        icon = [UIImage imageNamed:@"Icon-60@2x.png"];
        if (icon == nil)
            icon = [UIImage imageNamed:@"Icon.png"];
    });
    return icon;
}

+ (UIImage *)imageWithString:(NSString *)string side:(CGFloat)side foregroundColor:(UIColor *)foregroundColor backgroundColor:(UIColor *)backgroundColor icon:(UIImage *)icon
{
    if (string.length == 0 || side < 1.0f)
        return nil;

    OGPlatformQRCodeMatrix *matrix = OGPlatformQRCodeEncode(string, icon != nil ? 3 : 1);
    if (matrix == nil)
        return nil;

    int moduleCount = matrix.size;
    int iconModules = 0;
    if (icon != nil)
    {
        iconModules = (int)floor((double)moduleCount * 0.24);
        if (((moduleCount - iconModules) & 1) != 0)
            iconModules++;
    }
    int iconStart = (moduleCount - iconModules) / 2;
    CGFloat step = side / ((CGFloat)moduleCount + 2.0f);

    bool (^isDark)(int, int) = ^bool(int x, int y)
    {
        if (x < 0 || y < 0 || x >= moduleCount || y >= moduleCount)
            return false;
        if ((x < 7 && y < 7) || (x >= moduleCount - 7 && y < 7) || (x < 7 && y >= moduleCount - 7))
            return false;
        return [matrix isDarkAtX:x y:y];
    };

    CGMutablePathRef path = CGPathCreateMutable();
    for (int y = 0; y < moduleCount; y++)
    {
        for (int x = 0; x < moduleCount; x++)
        {
            if (isDark(x, y))
            {
                isDark(x, y - 1);
                isDark(x, y + 1);
                isDark(x - 1, y);
                isDark(x + 1, y);
                TGQRCodeAddRoundedRect(path, CGRectMake(step + step * x, step + step * y, step, step), 0.0f);
            }
        }
    }

    CGMutablePathRef finderPath = CGPathCreateMutable();
    CGFloat cornerRadius = step * 1.1f;
    for (int index = 0; index < 3; index++)
    {
        int x = index == 1 ? moduleCount - 7 : 0;
        int y = index == 2 ? moduleCount - 7 : 0;
        CGRect outer = CGRectMake(step + step * x, step + step * y, step * 7.0f, step * 7.0f);
        CGRect inner = CGRectInset(outer, step, step);
        CGRect center = CGRectInset(outer, step * 2.0f, step * 2.0f);
        TGQRCodeAddRoundedRect(finderPath, outer, cornerRadius);
        TGQRCodeAddRoundedRect(finderPath, inner, cornerRadius);
        TGQRCodeAddRoundedRect(finderPath, center, cornerRadius);
    }

    bool opaque = false;
    if (backgroundColor != nil)
        opaque = CGColorGetAlpha(backgroundColor.CGColor) >= 1.0f;

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), opaque, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();

    if (backgroundColor != nil)
    {
        CGContextSetFillColorWithColor(context, backgroundColor.CGColor);
        CGContextFillRect(context, CGRectMake(0.0f, 0.0f, side, side));
    }
    UIColor *actualForegroundColor = foregroundColor ?: [UIColor blackColor];
    CGContextSetFillColorWithColor(context, actualForegroundColor.CGColor);
    CGContextAddPath(context, path);
    CGContextFillPath(context);
    CGContextAddPath(context, finderPath);
    CGContextEOFillPath(context);
    CGPathRelease(path);
    CGPathRelease(finderPath);

    if (icon != nil && iconModules >= 1)
    {
        CGRect iconRect = CGRectMake(step + step * iconStart, step + step * iconStart, step * iconModules, step * iconModules);
        iconRect = CGRectInset(iconRect, step * 0.6f, step * 0.6f);
        CGContextSaveGState(context);
        CGContextAddRect(context, iconRect);
        CGContextClip(context);
        CGContextSetInterpolationQuality(context, kCGInterpolationHigh);
        [icon drawInRect:iconRect];
        CGContextRestoreGState(context);
    }

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

@end
