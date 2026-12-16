#ifndef TGGROUPCALLIOS6BRIDGE_H
#define TGGROUPCALLIOS6BRIDGE_H

#include <stdint.h>
#include "../thirdparty/TgVoipWebrtcIOS6/include/tgcalls/TGIOS6CxxCompat.h"
#include <string>
#include <vector>

namespace tgcalls {
class VideoFrameSink;

struct Proxy {
    std::string host;
    uint16_t port;
};

namespace group {

enum class GroupConnectionMode {
    None = 0,
    Rtc = 1,
    Broadcast = 2
};

struct GroupAudioLevel {
    uint32_t ssrc;
    float level;
    bool hasVoice;
};

struct GroupVideoSourceGroup {
    std::string semantics;
    std::vector<uint32_t> sources;
};

struct GroupVideoChannelRequest {
    std::string endpointId;
    int32_t minQuality;
    int32_t maxQuality;
    std::vector<GroupVideoSourceGroup> sourceGroups;
};

struct GroupBroadcastPart {
    int32_t status;
    int64_t timestampMilliseconds;
    std::vector<uint8_t> data;
};

struct GroupInstanceConfiguration {
    int32_t maxAudioParticipants;
    int32_t maxVideoParticipants;
    int32_t audioBitrateKbit;
    int32_t videoBitrateKbit;
    bool conferenceSupported;
    std::shared_ptr<tgcalls::Proxy> proxy;
};

struct GroupInstanceCallbacks {
    std::function<void(bool, bool)> networkStateUpdated;
    std::function<void(std::vector<GroupAudioLevel> const &)> audioLevelsUpdated;
    std::function<void(int64_t, int64_t)> broadcastPartRequested;
    std::function<void()> currentTimeRequested;
    std::function<void()> rejoinNeeded;
};

class Ios6GroupInstance {
public:
    Ios6GroupInstance(GroupInstanceConfiguration const &configuration, GroupInstanceCallbacks const &callbacks);
    ~Ios6GroupInstance();

    void emitJoinPayload(std::function<void(uint32_t, std::string const &)> completion);
    void setJoinResponsePayload(std::string const &payload);
    void setConnectionMode(GroupConnectionMode mode, bool keepBroadcastIfWasEnabled);
    void setIsMuted(bool isMuted);
    void setVolume(uint32_t ssrc, double volume);
    void setRequestedVideoChannels(std::vector<GroupVideoChannelRequest> const &channels);
    void setVideoSink(std::string const &endpointId, std::shared_ptr<tgcalls::VideoFrameSink> const &sink);
    void handleBroadcastCurrentTime(int64_t timestamp);
    void handleBroadcastPart(GroupBroadcastPart const &part);
    void stop();
};

} // namespace group
} // namespace tgcalls

#endif
