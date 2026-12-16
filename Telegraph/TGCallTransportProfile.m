#import "TGCallTransportProfile.h"

#import "TGCallConnectionDescription.h"

@interface TGCallTransportProfile ()

@property (nonatomic, strong) TGCallConnectionDescription *defaultConnection;
@property (nonatomic, strong) NSArray *alternativeConnections;
@property (nonatomic, strong) NSArray *webrtcConnections;
@property (nonatomic, strong) NSString *customParameters;
@property (nonatomic) int32_t minLayer;
@property (nonatomic) int32_t maxLayer;
@property (nonatomic, strong) NSArray *libraryVersions;

@end

@implementation TGCallTransportProfile

- (instancetype)initWithDefaultConnection:(TGCallConnectionDescription *)defaultConnection alternativeConnections:(NSArray *)alternativeConnections
{
    return [self initWithDefaultConnection:defaultConnection alternativeConnections:alternativeConnections webrtcConnections:nil customParameters:nil minLayer:0 maxLayer:0 libraryVersions:nil];
}

- (instancetype)initWithDefaultConnection:(TGCallConnectionDescription *)defaultConnection alternativeConnections:(NSArray *)alternativeConnections webrtcConnections:(NSArray *)webrtcConnections customParameters:(NSString *)customParameters minLayer:(int32_t)minLayer maxLayer:(int32_t)maxLayer libraryVersions:(NSArray *)libraryVersions
{
    self = [super init];
    if (self != nil)
    {
        _defaultConnection = defaultConnection;
        _alternativeConnections = alternativeConnections != nil ? alternativeConnections : @[];
        _webrtcConnections = webrtcConnections != nil ? webrtcConnections : @[];
        _customParameters = customParameters.length != 0 ? [customParameters copy] : @"";
        _minLayer = minLayer;
        _maxLayer = maxLayer;
        _libraryVersions = libraryVersions != nil ? libraryVersions : @[];
    }
    return self;
}

@end
