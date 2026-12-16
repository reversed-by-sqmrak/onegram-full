
#import "MTOnegramWebSocketPoolEntry.h"

#import "GCDAsyncSocket.h"
#import "MTOnegramWebSocketPool.h"

@interface MTOnegramWebSocketPoolEntry () <GCDAsyncSocketDelegate>

@end

@implementation MTOnegramWebSocketPoolEntry

- (void)socketDidDisconnect:(GCDAsyncSocket *)socket withError:(NSError *)__unused error
{
    if (_socket == socket)
        [[MTOnegramWebSocketPool sharedPool] entryDisconnected:self];
}

@end
