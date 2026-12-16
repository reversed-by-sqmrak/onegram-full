#import <Foundation/Foundation.h>

@class TGCallConnectionDescription;

@interface TGCallTransportProfile : NSObject

@property (nonatomic, strong, readonly) TGCallConnectionDescription *defaultConnection;
@property (nonatomic, strong, readonly) NSArray *alternativeConnections;
@property (nonatomic, strong, readonly) NSArray *webrtcConnections;
@property (nonatomic, strong, readonly) NSString *customParameters;
@property (nonatomic, readonly) int32_t minLayer;
@property (nonatomic, readonly) int32_t maxLayer;
@property (nonatomic, strong, readonly) NSArray *libraryVersions;

- (instancetype)initWithDefaultConnection:(TGCallConnectionDescription *)defaultConnection alternativeConnections:(NSArray *)alternativeConnections;
- (instancetype)initWithDefaultConnection:(TGCallConnectionDescription *)defaultConnection alternativeConnections:(NSArray *)alternativeConnections webrtcConnections:(NSArray *)webrtcConnections customParameters:(NSString *)customParameters minLayer:(int32_t)minLayer maxLayer:(int32_t)maxLayer libraryVersions:(NSArray *)libraryVersions;

@end
