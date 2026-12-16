#import <Foundation/Foundation.h>

@interface VLESSHapp : NSObject

+ (BOOL)isLink:(id)link;
+ (NSString *)openedPath:(NSString *)path;
+ (int)resolveLink:(NSString *)link text:(NSString **)text;
+ (NSString *)userAgent;
+ (NSDictionary *)profileFieldsInText:(NSString *)text;

@end
