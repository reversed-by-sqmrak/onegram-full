#import <Foundation/Foundation.h>

@interface VLESSIncy : NSObject

+ (BOOL)isLink:(id)link;
+ (NSString *)sourceOfLink:(NSString *)link name:(NSString **)name;

@end
