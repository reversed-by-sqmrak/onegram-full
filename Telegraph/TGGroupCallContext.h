#import <Foundation/Foundation.h>

@class TGGroupCallSourceGroup;
@class TGGroupCallVideoChannelRequest;

@interface TGGroupCallContext : NSObject

@property (nonatomic, copy) void (^networkStateChanged)(bool isConnected, bool isTransitioningFromBroadcastToRtc);
@property (nonatomic, copy) void (^audioLevelsUpdated)(NSArray *levels);
@property (nonatomic, copy) void (^broadcastPartRequested)(int64_t timestampMilliseconds, int64_t durationMilliseconds);
@property (nonatomic, copy) void (^currentTimeRequested)(void);
@property (nonatomic, copy) void (^rejoinNeeded)(void);

+ (bool)supportsVideo;

- (void)emitJoinPayload:(void (^)(NSString *payload, int32_t ssrc))completion;
- (void)setJoinResponsePayload:(NSString *)payload;
- (void)setConnectionMode:(int32_t)connectionMode keepBroadcastConnectedIfWasEnabled:(bool)keepBroadcastConnectedIfWasEnabled;
- (void)setIsMuted:(bool)isMuted;
- (void)setVolume:(double)volume forSsrc:(uint32_t)ssrc;
- (void)setRequestedVideoChannels:(NSArray *)channels;
- (void)setVideoView:(id)view forEndpointId:(NSString *)endpointId;
- (void)handleCurrentTime:(int64_t)currentTime;
- (void)handleBroadcastPartWithTimestamp:(int64_t)timestamp status:(int32_t)status data:(NSData *)data;
- (void)stop;

@end
