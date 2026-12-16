#import "OGTLGroupCallParticipantVideoParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLGroupCallParticipantVideo.h"
#import "OGTLParserSupport.h"

@implementation OGTLGroupCallParticipantVideoParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    TLGroupCallParticipantVideo$groupCallParticipantVideo *result = [[TLGroupCallParticipantVideo$groupCallParticipantVideo alloc] init];
    int32_t flags = [is readInt32];
    result.flags = flags;
    result.endpoint = [is readString];
    result.source_groups = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;
    if ((flags & 2) != 0)
        result.audio_source = [is readInt32];
    return result;
}

@end

#endif
