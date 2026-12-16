#import "AWGUDPAssociation.h"
#include <pthread.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/uio.h>
#include <unistd.h>

@implementation AWGUDPAssociation {
    pthread_mutex_t _mutex;
    int _fd;
    struct sockaddr_in _client;
    char _hasClient;
}

- (instancetype)initWithDescriptor:(int)descriptor {
    self = [super init];
    if (self) {
        pthread_mutex_init(&_mutex, NULL);
        _fd = descriptor;
    }
    return self;
}

- (void)dealloc {
    pthread_mutex_destroy(&_mutex);
    [super dealloc];
}

- (BOOL)acceptsSender:(const struct sockaddr_in *)sender {
    if (!sender || sender->sin_family != AF_INET) return NO;
    if (sender->sin_addr.s_addr != htonl(INADDR_LOOPBACK)) return NO;
    if (sender->sin_port == 0) return NO;
    pthread_mutex_lock(&_mutex);
    if (!_hasClient) {
        memcpy(&_client, sender, sizeof(_client));
        _hasClient = 1;
    }
    in_port_t clientPort = _client.sin_port;
    pthread_mutex_unlock(&_mutex);
    return clientPort == sender->sin_port;
}

- (void)invalidate {
    pthread_mutex_lock(&_mutex);
    _fd = -1;
    pthread_mutex_unlock(&_mutex);
}

- (void)ipStackDidReceiveUDPFromAddress:(unsigned int)address
                                   port:(unsigned short)port
                                  bytes:(const char *)bytes
                                 length:(unsigned int)length {
    uint8_t header[10];
    memset(header, 0, sizeof(header));
    header[3] = 1;
    memcpy(header + 4, &address, 4);
    header[8] = (uint8_t)(port >> 8);
    header[9] = (uint8_t)port;
    struct iovec vectors[2];
    vectors[0].iov_base = header;
    vectors[0].iov_len = sizeof(header);
    vectors[1].iov_base = (void *)bytes;
    vectors[1].iov_len = length;
    struct msghdr message;
    memset(&message, 0, sizeof(message));
    message.msg_iov = vectors;
    message.msg_iovlen = 2;
    pthread_mutex_lock(&_mutex);
    if (_fd >= 0 && _hasClient) {
        message.msg_name = &_client;
        message.msg_namelen = sizeof(_client);
        sendmsg(_fd, &message, 0);
    }
    pthread_mutex_unlock(&_mutex);
}

@end
