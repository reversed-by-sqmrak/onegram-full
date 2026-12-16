#import <UIKit/UIKit.h>

@interface TGQRCodeImage : NSObject

+ (UIImage *)applicationIcon;
+ (UIImage *)imageWithString:(NSString *)string side:(CGFloat)side foregroundColor:(UIColor *)foregroundColor backgroundColor:(UIColor *)backgroundColor icon:(UIImage *)icon;

@end
