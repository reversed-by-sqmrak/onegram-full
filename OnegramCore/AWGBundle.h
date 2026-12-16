#import <Foundation/Foundation.h>

@interface AWGBundle : NSObject

+ (BOOL)isBundleText:(id)text;
+ (NSDictionary *)documentFromData:(NSData *)data;
+ (NSDictionary *)documentFromText:(NSString *)text;

@end
