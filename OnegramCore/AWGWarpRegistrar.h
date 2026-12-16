#import <Foundation/Foundation.h>

@class AWGConfig;

extern NSString * const kAWGWarpErrorDomain;

@interface AWGWarpRegistrar : NSObject

+ (AWGConfig *)generateConfigWithError:(NSError **)error;
+ (AWGConfig *)generateConfigWithPrivateKey:(NSString *)privateKeyBase64 error:(NSError **)error;
+ (AWGConfig *)generateConfigWithPrivateKey:(NSString *)privateKeyBase64 socksPort:(uint16_t)socksPort error:(NSError **)error;
+ (AWGConfig *)generateConfigThroughSOCKS:(int (^)(NSError **))socketOpener error:(NSError **)error;
+ (NSData *)performRequest:(NSString *)method pathSuffix:(NSString *)pathSuffix body:(NSData *)body accessToken:(NSString *)accessToken socksPort:(uint16_t)socksPort socketOpener:(int (^)(NSError **))socketOpener error:(NSError **)error;
+ (AWGConfig *)registerWithPrivateKey:(NSString *)privateKeyBase64 socksPort:(uint16_t)socksPort socketOpener:(int (^)(NSError **))socketOpener error:(NSError **)error;
+ (id)enrollMASQUEWithSocksPort:(uint16_t)socksPort socketOpener:(int (^)(NSError **))socketOpener error:(NSError **)error;

+ (NSString *)randomWarpEndpoint;
+ (NSArray *)warpPrefixes;
+ (void)rotateEndpointForConfig:(AWGConfig *)config;
+ (void)applyWarpObfuscationProfile:(AWGConfig *)config;

@end
