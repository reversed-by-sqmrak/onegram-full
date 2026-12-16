#import "TGOnegramAppIcon.h"

@implementation TGOnegramAppIcon

- (instancetype)initWithDictionary:(NSDictionary *)dictionary defaultIdentifier:(NSString *)defaultIdentifier
{
    self = [super init];
    if (self != nil)
    {
        _identifier = dictionary[@"Id"];
        _year = dictionary[@"Year"];
        _source = dictionary[@"Source"];
        _isDefault = [_identifier isEqualToString:defaultIdentifier];
    }
    return self;
}

- (UIImage *)previewImage
{
    NSString *directory = [[[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"AppIcons"] stringByAppendingPathComponent:_identifier];
    UIImage *image = [UIImage imageWithContentsOfFile:[directory stringByAppendingPathComponent:(UIScreen.mainScreen.scale > 1.5f ? @"Icon@2x.png" : @"Icon.png")]];
    if (UIScreen.mainScreen.scale > 1.5f && image.CGImage != NULL)
        return [UIImage imageWithCGImage:image.CGImage scale:2.0f orientation:UIImageOrientationUp];
    return image;
}

@end
