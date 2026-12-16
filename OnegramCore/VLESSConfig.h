#import "OGCoreSupport.h"

typedef NS_ENUM(NSInteger, VLSecurity) {
    VLSecurityNone = 0,   
    VLSecurityTLS,        
    VLSecurityReality,
    VLSecurityUnknown
};

typedef NS_ENUM(NSInteger, VLTransportKind) {
    VLTransportTCP = 0,
    VLTransportWS,        
    VLTransportXHTTP,
    VLTransportGRPC,
    VLTransportHTTPUpgrade,
    VLTransportUnknown
};

typedef struct {
    int var0;
    int var1;
    int var2;
    char var3[256];
    char var4[1024];
    char var5[1024];
    char var6[512];
    char var7[16][64];
    char var8[16][512];
    int var9;
    char var10[1024];
    int var11;
    struct { int var0; int var1; } var12;
    int var13;
    int var14;
    char var15[64];
    char var16[64];
    int var17;
    int var18;
    struct { int var0; int var1; } var19;
    char var20[16];
    int var21;
    char var22[64];
    char var23[128];
    struct { int var0; int var1; } var24;
    int var25;
    char var26[64];
    int var27;
    char var28[64];
    struct { int var0; int var1; } var29;
    struct { int var0; int var1; } var30;
    int var31;
    int var32;
    unsigned int var33;
    struct {
        struct { int var0; int var1; } var0;
        struct { int var0; int var1; } var1;
        struct { int var0; int var1; } var2;
        struct { int var0; int var1; } var3;
        struct { int var0; int var1; } var4;
        int var5;
        int var6;
        int var7;
        unsigned int var8;
    } var34;
} VLTransportOptions;

typedef struct {
    int var0;
    char var1[512];
    int var2;
    unsigned char var3[16];
    int var4;
} VLICodecOptions;

@interface VLESSConfig : NSObject

@property (nonatomic, copy)   NSString *name;      
@property (nonatomic, copy)   NSString *host;
@property (nonatomic, assign) uint16_t  port;
@property (nonatomic, copy)   NSString *uuid;
@property (nonatomic, assign) int protocol;
@property (nonatomic, assign) VLSecurity security;
@property (nonatomic, assign) VLTransportKind transport;
@property (nonatomic, copy)   NSString *sni;        
@property (nonatomic, copy)   NSString *encryption;
@property (nonatomic, copy)   NSString *headerType;
@property (nonatomic, copy)   NSString *flow;       
@property (nonatomic, copy)   NSString *packetEncoding;
@property (nonatomic, copy)   NSString *path;       
@property (nonatomic, copy)   NSString *hostHeader; 
@property (nonatomic, copy)   NSString *publicKey;  
@property (nonatomic, copy)   NSString *shortID;    
@property (nonatomic, copy)   NSString *fingerprint;
@property (nonatomic, copy)   NSString *xrayVersion;
@property (nonatomic, copy)   NSArray  *alpn;
@property (nonatomic, assign) BOOL allowInsecure;
@property (nonatomic, copy)   NSString *serviceName;
@property (nonatomic, copy)   NSString *authority;
@property (nonatomic, copy)   NSString *grpcUserAgent;
@property (nonatomic, assign) int grpcIdleTimeout;
@property (nonatomic, assign) int grpcHealthCheckTimeout;
@property (nonatomic, assign) int grpcInitialWindowSize;
@property (nonatomic, assign) BOOL grpcPermitWithoutStream;
@property (nonatomic, copy)   NSString *mode;
@property (nonatomic, copy)   NSDictionary *extra;
@property (nonatomic, assign) BOOL extraInvalid;
@property (nonatomic, copy)   NSString *username;
@property (nonatomic, copy)   NSString *password;
@property (nonatomic, copy)   NSString *method;
@property (nonatomic, copy)   NSString *plugin;
@property (nonatomic, assign) int alterID;
@property (nonatomic, copy)   NSDictionary *wireGuard;
@property (nonatomic, copy)   NSString *obfsPassword;
@property (nonatomic, copy)   NSString *pinnedCertificate;
@property (nonatomic, copy)   NSString *hopPorts;
@property (nonatomic, assign) int hopInterval;
@property (nonatomic, assign) int earlyData;
@property (nonatomic, copy)   NSString *earlyDataHeader;
@property (nonatomic, assign) int heartbeatPeriod;

+ (instancetype)configFromURI:(NSString *)uri;

+ (NSArray *)linesFromText:(NSString *)text;
+ (NSArray *)linesFromText:(NSString *)text skipped:(NSString **)skipped;

+ (NSString *)line:(NSString *)line named:(NSString *)name;

- (void)applyQuery:(NSDictionary *)query defaultSecurity:(NSString *)defaultSecurity;
- (BOOL)parseStandardURI:(NSString *)uri protocol:(int)protocol;
- (BOOL)parseVMessURI:(NSString *)uri;
- (BOOL)parseShadowsocksURI:(NSString *)uri;
- (BOOL)parseHysteriaURI:(NSString *)uri;
- (BOOL)parseWireGuardURI:(NSString *)uri;
- (BOOL)parseProxyURI:(NSString *)uri protocol:(int)protocol secure:(BOOL)secure;
- (NSArray *)hopPortRanges;
- (BOOL)usesAmnezia;
- (NSString *)transportTag;
- (NSString *)tags;
- (NSString *)connectionIdentity;
- (BOOL)usesHTTPTransport;
- (VLESSConfig *)downloadConfig;
- (int)resolvedXHTTPMode;
- (BOOL)fillTransportOptions:(VLTransportOptions *)options;
- (BOOL)fillCodecOptions:(VLICodecOptions *)options;
- (BOOL)supportsDatagrams;
- (BOOL)usesVision;
- (BOOL)carriesConeDatagramsToPort:(uint16_t)port;
- (id)wireGuardConfig;

- (BOOL)isSupported;
- (NSString *)unsupportedReason;

- (NSString *)summary;

@end
