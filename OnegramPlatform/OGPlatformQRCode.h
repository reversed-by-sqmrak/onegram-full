#import <UIKit/UIKit.h>

@class OGPlatformQRCodeMatrix;

FOUNDATION_EXPORT NSString *OGPlatformReadQRCode(UIImage *image);
FOUNDATION_EXPORT NSArray *OGPlatformDetectQRCodes(UIImage *image);
FOUNDATION_EXPORT OGPlatformQRCodeMatrix *OGPlatformQRCodeEncode(NSString *text, int errorCorrectionLevel);
