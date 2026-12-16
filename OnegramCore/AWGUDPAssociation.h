#import <Foundation/Foundation.h>
#include <netinet/in.h>

@interface AWGUDPAssociation : NSObject

- (instancetype)initWithDescriptor:(int)descriptor;
- (void)dealloc;
- (BOOL)acceptsSender:(const struct sockaddr_in *)sender;
- (void)invalidate;
- (void)ipStackDidReceiveUDPFromAddress:(unsigned int)address
                                   port:(unsigned short)port
                                  bytes:(const char *)bytes
                                 length:(unsigned int)length;

@end
