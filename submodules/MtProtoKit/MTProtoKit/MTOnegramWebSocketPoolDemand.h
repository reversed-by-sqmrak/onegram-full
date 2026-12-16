
#import <Foundation/Foundation.h>

@interface MTOnegramWebSocketPoolDemand : NSObject

@property (nonatomic, strong) NSArray *candidates;
@property (nonatomic, strong) NSString *path;
@property (nonatomic, strong) NSString *interface;
@property (nonatomic) double verificationTime;
@property (nonatomic) double lastDemand;

@end
