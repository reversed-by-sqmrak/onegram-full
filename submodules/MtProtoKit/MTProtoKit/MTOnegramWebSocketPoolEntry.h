
#import <Foundation/Foundation.h>

@class GCDAsyncSocket;
@class MTOnegramWebSocketRoute;

@interface MTOnegramWebSocketPoolEntry : NSObject

@property (nonatomic) double createdAt;
@property (nonatomic, strong) GCDAsyncSocket *socket;
@property (nonatomic, strong) MTOnegramWebSocketRoute *route;
@property (nonatomic, strong) NSString *key;

- (void)socketDidDisconnect:(GCDAsyncSocket *)socket withError:(NSError *)error;

@end
