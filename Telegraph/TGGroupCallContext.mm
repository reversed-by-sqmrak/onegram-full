#import "TGGroupCallContext.h"

#import <memory>
#import <string>
#import <vector>

#import "TGGroupCallIos6Bridge.h"
#import "TGGroupCallContextEventRelay.h"
#import "TGGroupCallAudioLevel.h"
#import "TGGroupCallSourceGroup.h"
#import "TGGroupCallVideoChannelRequest.h"
#import "../OnegramRuntime/OGDeviceTier.h"
#import "../OnegramCore/OGOnegramCore.h"
#import "TGCallVideoNative.h"

@interface OGOnegramCore (TGGroupCallDatagramProxy)
- (uint16_t)datagramProxyPort;
@end

using namespace tgcalls::group;

@implementation TGGroupCallContext
{
    std::shared_ptr<Ios6GroupInstance> _instance;
    TGGroupCallContextEventRelay *_relay;
}

+ (bool)supportsVideo
{
    return OGDeviceTierCurrent() != OGDeviceTierLow;
}

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        _relay = [[TGGroupCallContextEventRelay alloc] init];
        _relay.context = self;

        GroupInstanceConfiguration configuration;
        configuration.maxAudioParticipants = 20;
        configuration.maxVideoParticipants = 5;
        configuration.audioBitrateKbit = 32000;
        configuration.videoBitrateKbit = 16;
        configuration.conferenceSupported = true;

        switch (OGDeviceTierCurrent())
        {
            case OGDeviceTierLow:
                configuration.maxAudioParticipants = 60;
                configuration.maxVideoParticipants = 1;
                configuration.audioBitrateKbit = 24000;
                configuration.videoBitrateKbit = 3;
                break;
            case OGDeviceTierMedium:
                configuration.maxAudioParticipants = 40;
                configuration.maxVideoParticipants = 3;
                configuration.audioBitrateKbit = 32000;
                configuration.videoBitrateKbit = 6;
                break;
            case OGDeviceTierHigh:
                configuration.maxAudioParticipants = 20;
                configuration.maxVideoParticipants = 5;
                configuration.audioBitrateKbit = 32000;
                configuration.videoBitrateKbit = 12;
                break;
        }

        id core = [OGOnegramCore sharedCore];
        uint16_t datagramProxyPort = [core datagramProxyPort];
        if (datagramProxyPort != 0)
        {
            std::shared_ptr<tgcalls::Proxy> proxy = std::make_shared<tgcalls::Proxy>();
            proxy->host = "127.0.0.1";
            proxy->port = datagramProxyPort;
            configuration.proxy = proxy;
        }

        TGGroupCallContextEventRelay *relay = _relay;
        GroupInstanceCallbacks callbacks;
        callbacks.networkStateUpdated = [relay](bool isConnected, bool isTransitioning)
        {
            TGGroupCallContext *context = relay.context;
            if (context == nil)
                return;
            void (^block)(bool, bool) = context.networkStateChanged;
            if (block != nil)
                block(isConnected, isTransitioning);
        };
        callbacks.audioLevelsUpdated = [relay](std::vector<GroupAudioLevel> const &levels)
        {
            TGGroupCallContext *context = relay.context;
            if (context == nil)
                return;
            void (^block)(NSArray *) = context.audioLevelsUpdated;
            if (block != nil)
            {
                NSMutableArray *converted = [[NSMutableArray alloc] initWithCapacity:levels.size()];
                for (const GroupAudioLevel &level : levels)
                {
                    TGGroupCallAudioLevel *audioLevel = [[TGGroupCallAudioLevel alloc] initWithSsrc:level.ssrc level:level.level hasVoice:level.hasVoice];
                    [converted addObject:audioLevel];
                }
                block(converted);
            }
        };
        callbacks.broadcastPartRequested = [relay](int64_t timestamp, int64_t duration)
        {
            TGGroupCallContext *context = relay.context;
            if (context == nil)
                return;
            void (^block)(int64_t, int64_t) = context.broadcastPartRequested;
            if (block != nil)
                block(timestamp, duration);
        };
        callbacks.currentTimeRequested = [relay]
        {
            TGGroupCallContext *context = relay.context;
            if (context == nil)
                return;
            void (^block)(void) = context.currentTimeRequested;
            if (block != nil)
                block();
        };
        callbacks.rejoinNeeded = [relay]
        {
            TGGroupCallContext *context = relay.context;
            if (context == nil)
                return;
            void (^block)(void) = context.rejoinNeeded;
            if (block != nil)
                block();
        };

        _instance = std::shared_ptr<Ios6GroupInstance>(new Ios6GroupInstance(configuration, callbacks));
    }
    return self;
}

- (void)dealloc
{
    [self stop];
}

- (void)emitJoinPayload:(void (^)(NSString *payload, int32_t ssrc))completion
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>())
        return;

    void (^copiedCompletion)(NSString *, int32_t) = [completion copy];
    _instance->emitJoinPayload([copiedCompletion](uint32_t ssrc, std::string const &payload)
    {
        NSString *string = [[NSString alloc] initWithBytes:payload.data() length:payload.size() encoding:NSUTF8StringEncoding];
        copiedCompletion(string, (int32_t)ssrc);
    });
}

- (void)setJoinResponsePayload:(NSString *)payload
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>() || payload == nil)
        return;
    const char *utf8String = payload.UTF8String;
    if (utf8String == NULL)
        return;
    _instance->setJoinResponsePayload(std::string(utf8String));
}

- (void)setConnectionMode:(int32_t)connectionMode keepBroadcastConnectedIfWasEnabled:(bool)keepBroadcastConnectedIfWasEnabled
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>())
        return;
    _instance->setConnectionMode((GroupConnectionMode)connectionMode, keepBroadcastConnectedIfWasEnabled);
}

- (void)setIsMuted:(bool)isMuted
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>())
        return;
    _instance->setIsMuted(isMuted);
}

- (void)setVolume:(double)volume forSsrc:(uint32_t)ssrc
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>())
        return;
    _instance->setVolume(ssrc, volume);
}

- (void)setRequestedVideoChannels:(NSArray *)channels
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>())
        return;

    std::vector<GroupVideoChannelRequest> convertedChannels;
    for (TGGroupCallVideoChannelRequest *request in channels)
    {
        GroupVideoChannelRequest convertedRequest;
        if (request.endpointId != nil && request.endpointId.UTF8String != NULL)
            convertedRequest.endpointId = request.endpointId.UTF8String;
        convertedRequest.minQuality = request.minQuality;
        convertedRequest.maxQuality = request.maxQuality;
        for (TGGroupCallSourceGroup *sourceGroup in request.sourceGroups)
        {
            GroupVideoSourceGroup convertedSourceGroup;
            if (sourceGroup.semantics != nil && sourceGroup.semantics.UTF8String != NULL)
                convertedSourceGroup.semantics = sourceGroup.semantics.UTF8String;
            for (NSNumber *source in sourceGroup.sources)
                convertedSourceGroup.sources.push_back((uint32_t)source.intValue);
            convertedRequest.sourceGroups.push_back(convertedSourceGroup);
        }
        convertedChannels.push_back(convertedRequest);
    }
    _instance->setRequestedVideoChannels(convertedChannels);
}

- (void)setVideoView:(id)view forEndpointId:(NSString *)endpointId
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>() || endpointId.length == 0)
        return;

    std::shared_ptr<tgcalls::VideoFrameSink> sink;
    if (view != nil)
        sink = [view frameSink];
    if (endpointId.UTF8String != NULL)
        _instance->setVideoSink(std::string(endpointId.UTF8String), sink);
}

- (void)handleCurrentTime:(int64_t)currentTime
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>())
        return;
    _instance->handleBroadcastCurrentTime(currentTime);
}

- (void)handleBroadcastPartWithTimestamp:(int64_t)timestamp status:(int32_t)status data:(NSData *)data
{
    if (_instance == std::shared_ptr<Ios6GroupInstance>())
        return;

    GroupBroadcastPart part;
    if (status >= 0 && status <= 3)
        part.status = status;
    else
        part.status = 1;
    part.timestampMilliseconds = timestamp;
    if (data.length != 0)
    {
        const uint8_t *bytes = (const uint8_t *)data.bytes;
        part.data.assign(bytes, bytes + data.length);
    }
    _instance->handleBroadcastPart(part);
}

- (void)stop
{
    if (_instance != std::shared_ptr<Ios6GroupInstance>())
    {
        _instance->stop();
        _instance.reset();
    }
}

@end
