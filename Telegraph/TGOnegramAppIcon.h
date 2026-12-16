#import <UIKit/UIKit.h>

@interface TGOnegramAppIcon : NSObject

@property (nonatomic, strong, readonly) NSString *identifier;
@property (nonatomic, strong, readonly) NSString *year;
@property (nonatomic, strong, readonly) NSString *source;
@property (nonatomic, readonly) bool isDefault;

- (instancetype)initWithDictionary:(NSDictionary *)dictionary defaultIdentifier:(NSString *)defaultIdentifier;
- (UIImage *)previewImage;

@end
