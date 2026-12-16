#import "TGCollectionMenuController.h"

@interface TGAuthSessionsController : TGCollectionMenuController

+ (bool)confirmLoginTokenFromLink:(NSString *)link;
+ (void)showSessionError:(id)error;
- (void)confirmLoginToken:(NSData *)token;

@end
