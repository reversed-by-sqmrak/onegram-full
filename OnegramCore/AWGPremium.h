#import <Foundation/Foundation.h>

@interface AWGPremium : NSObject

+ (AWGPremium *)shared;
+ (BOOL)isKeyText:(id)text;

- (NSData *)postBody:(NSData *)body
                 path:(NSString *)path
            socksPort:(unsigned short)socksPort
           statusCode:(int *)statusCode
          unreachable:(BOOL *)unreachable
                error:(NSString **)error;
- (id)exchange:(NSDictionary *)request
          path:(NSString *)path
     apiStatus:(int *)apiStatus
         error:(NSString **)error;
- (id)requestForFields:(NSDictionary *)fields
               country:(NSString *)country
          installation:(NSString *)installation;
- (id)profileForKey:(NSString *)key
            country:(NSString *)country
       installation:(NSString *)installation
              error:(NSString **)error;
- (id)releaseKey:(NSString *)key
         country:(NSString *)country
    installation:(NSString *)installation;
- (BOOL)storeProfileForKey:(NSString *)key country:(NSString *)country error:(NSString **)error;
- (BOOL)activateKey:(NSString *)key error:(NSString **)error;
- (BOOL)selectCountry:(NSString *)country error:(NSString **)error;
- (BOOL)refresh:(NSString **)error;
- (BOOL)forget:(NSString **)message error:(NSString **)error;

@end
