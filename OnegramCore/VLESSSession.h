#import "OGCoreSupport.h"
#import "VLESSConfig.h"

typedef NS_ENUM(NSInteger, VLProbeResult) {
    VLProbeOK = 0,           
    VLProbeNoRoute,          
    VLProbeTLSFailed,        
    VLProbeRejected,         
    VLProbeUnsupported       
};

@interface VLESSSession : NSObject

- (instancetype)initWithConfig:(VLESSConfig *)config;
@property (nonatomic, readonly) VLESSConfig *config;
@property (nonatomic, readonly) NSString *lastFailure;
+ (NSString *)descriptionForConnectFailure:(int)failure;
- (NSString *)protocolName;
- (NSString *)upgradeName;
- (BOOL)isCancelled;
- (NSArray *)offeredALPN:(NSArray *)alpn;
- (BOOL)usesDatagramSocket;
- (void)cancel;

- (VLProbeResult)probeThroughHost:(NSString *)host
                             port:(uint16_t)port
                          timeout:(NSTimeInterval)timeout
                     latencyMillis:(int *)latencyMillis;

- (int)runProbeThroughHost:(NSString *)host
                      port:(uint16_t)port
                   timeout:(NSTimeInterval)timeout
             latencyMillis:(int *)latencyMillis;

- (void)relayUDPAssociation:(int)fd;

- (BOOL)relayClient:(int)clientFd host:(NSString *)host port:(uint16_t)port
            okReply:(NSData *)okReply initialData:(NSData *)initialData;

@end
