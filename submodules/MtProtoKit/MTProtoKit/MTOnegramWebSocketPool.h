
#import <Foundation/Foundation.h>

@class GCDAsyncSocket;
@class MTOnegramWebSocketAttempt;
@class MTOnegramWebSocketPoolEntry;
@class MTOnegramWebSocketRoute;

@interface MTOnegramWebSocketPool : NSObject

+ (MTOnegramWebSocketPool *)sharedPool;

- (NSMutableArray *)entriesForKey:(NSString *)key;
- (NSMutableArray *)attemptsForKey:(NSString *)key;
- (void)discardEntry:(MTOnegramWebSocketPoolEntry *)entry;
- (void)entryDisconnected:(MTOnegramWebSocketPoolEntry *)entry;
- (bool)demandIsRecentForKey:(NSString *)key;
- (void)refillKey:(NSString *)key;
- (void)noteDemandForKey:(NSString *)key candidates:(NSArray *)candidates path:(NSString *)path interface:(NSString *)interface verificationTime:(double)verificationTime;
- (GCDAsyncSocket *)takeSocketForKey:(NSString *)key route:(MTOnegramWebSocketRoute **)route;
- (void)storeSocket:(GCDAsyncSocket *)socket route:(MTOnegramWebSocketRoute *)route key:(NSString *)key;
- (void)adoptAttempt:(MTOnegramWebSocketAttempt *)attempt key:(NSString *)key;
- (void)onegramWebSocketAttemptOpened:(MTOnegramWebSocketAttempt *)attempt;
- (void)onegramWebSocketAttemptFailed:(MTOnegramWebSocketAttempt *)attempt;

@end
