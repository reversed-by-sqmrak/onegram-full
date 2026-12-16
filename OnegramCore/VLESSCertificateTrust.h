#import <Foundation/Foundation.h>

@class VLESSConfig;

@interface VLESSCertificateTrust : NSObject

+ (VLESSCertificateTrust *)shared;
+ (BOOL)appliesToConfig:(VLESSConfig *)config;

- (instancetype)init;
- (void)dealloc;
- (NSString *)keyForConfig:(VLESSConfig *)config;
- (void)save;
- (NSString *)rememberedCertificateForConfig:(VLESSConfig *)config;
- (BOOL)acceptCertificate:(NSString *)certificate forConfig:(VLESSConfig *)config verified:(BOOL)verified;
- (void)recordChangedCertificate:(NSString *)certificate forConfig:(VLESSConfig *)config;
- (BOOL)hasChangedCertificateForConfig:(VLESSConfig *)config;
- (void)trustChangedCertificateForConfig:(VLESSConfig *)config;
- (void)forgetConfig:(VLESSConfig *)config;

@end
