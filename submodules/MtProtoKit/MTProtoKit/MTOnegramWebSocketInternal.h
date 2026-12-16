
#import <Foundation/Foundation.h>

@class MTOnegramWebSocketRoute;

NSMutableDictionary *MTOnegramWebSocketEndpointPauses(void);

extern double MTOnegramWebSocketTLSRetryTime;

NSArray *MTOnegramWebSocketCandidates(NSArray *candidates);
void MTOnegramWebSocketUpdateRouteLatency(MTOnegramWebSocketRoute *route, double latency);
void MTOnegramWebSocketRecordRouteFailure(MTOnegramWebSocketRoute *route, bool rejected);
