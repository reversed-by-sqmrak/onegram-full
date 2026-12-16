
#import <Foundation/Foundation.h>

@class GCDAsyncSocket;
@class MTNetworkUsageCalculationInfo;
@class MTOnegramWebSocketAttempt;
@class MTOnegramWebSocketRoute;

@protocol MTOnegramWebSocketAttemptDelegate <NSObject>

- (void)onegramWebSocketAttemptOpened:(MTOnegramWebSocketAttempt *)attempt;
- (void)onegramWebSocketAttemptFailed:(MTOnegramWebSocketAttempt *)attempt;

@end

@interface MTOnegramWebSocketAttempt : NSObject

@property (nonatomic, weak) id<MTOnegramWebSocketAttemptDelegate> delegate;
@property (nonatomic, strong, readonly) MTOnegramWebSocketRoute *route;
@property (nonatomic, strong, readonly) NSError *error;
@property (nonatomic, readonly) bool rejected;
@property (nonatomic, readonly) bool skipped;
@property (nonatomic, readonly) double latency;
@property (nonatomic, strong, readonly) NSString *serverName;
@property (nonatomic, strong) NSString *poolKey;

- (instancetype)initWithRoute:(MTOnegramWebSocketRoute *)route path:(NSString *)path interface:(NSString *)interface verificationTime:(double)verificationTime usageCalculationInfo:(MTNetworkUsageCalculationInfo *)usageCalculationInfo;

- (void)trace:(NSString *)stage detail:(NSString *)detail;
- (void)armTimer;
- (void)start;
- (void)begin;
- (void)handshakeTimedOut;
- (void)endpointUnreachable;
- (void)skipUnreachableEndpoint;
- (void)cancel;
- (GCDAsyncSocket *)detachSocket;
- (void)failWithError:(NSError *)error rejected:(bool)rejected;
- (void)socket:(GCDAsyncSocket *)socket didConnectToHost:(NSString *)host port:(uint16_t)port;
- (void)socketDidSecure:(GCDAsyncSocket *)socket;
- (void)requestUpgrade;
- (void)socket:(GCDAsyncSocket *)socket didReadData:(NSData *)data withTag:(long)tag;
- (void)socketDidDisconnect:(GCDAsyncSocket *)socket withError:(NSError *)error;

@end
