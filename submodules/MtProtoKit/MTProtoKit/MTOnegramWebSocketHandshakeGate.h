
#import <Foundation/Foundation.h>

@class MTOnegramWebSocketAttempt;
@class MTOnegramWebSocketGateState;

@interface MTOnegramWebSocketHandshakeGate : NSObject

+ (MTOnegramWebSocketHandshakeGate *)sharedGate;

- (MTOnegramWebSocketGateState *)stateForServer:(NSString *)serverName;
- (void)enqueueAttempt:(MTOnegramWebSocketAttempt *)attempt;
- (void)attemptFinished:(MTOnegramWebSocketAttempt *)attempt stalled:(bool)stalled succeeded:(bool)succeeded;
- (void)dropWaitingAttemptsForServer:(NSString *)serverName;
- (MTOnegramWebSocketAttempt *)nextAttemptInState:(MTOnegramWebSocketGateState *)state now:(double)now;
- (void)pumpServer:(NSString *)serverName;

@end
