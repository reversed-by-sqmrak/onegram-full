
#import <Foundation/Foundation.h>

@interface MTOnegramWebSocketGateState : NSObject

@property (nonatomic, strong, readonly) NSMutableArray *waiting;
@property (nonatomic, strong, readonly) NSMutableArray *running;
@property (nonatomic, strong, readonly) NSMutableArray *starts;
@property (nonatomic, strong, readonly) NSMutableDictionary *stalls;
@property (nonatomic, strong, readonly) NSMutableDictionary *pausedUntil;
@property (nonatomic) bool pumpScheduled;

- (double)pausedUntilForServerName:(NSString *)serverName;

@end
