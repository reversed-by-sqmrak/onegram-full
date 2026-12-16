#import "OGTLGroupCallParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLGroupCall.h"
#import "OGTLParserSupport.h"

@implementation OGTLGroupCallParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    if (signature == 2004925620)
    {
        TLGroupCall$groupCallDiscarded *result = [[TLGroupCall$groupCallDiscarded alloc] init];
        result.n_id = [is readInt64];
        result.access_hash = [is readInt64];
        result.duration = [is readInt32];
        return result;
    }

    TLGroupCall$groupCall *result = [[TLGroupCall$groupCall alloc] init];
    int32_t flags = [is readInt32];
    result.flags = flags;
    result.n_id = [is readInt64];
    result.access_hash = [is readInt64];
    result.participants_count = [is readInt32];
    if ((flags & 8) != 0)
        result.title = [is readString];
    if ((flags & 0x10) != 0)
        result.stream_dc_id = [is readInt32];
    if ((flags & 0x20) != 0)
        result.record_start_date = [is readInt32];
    if ((flags & 0x80) != 0)
        result.schedule_date = [is readInt32];
    if ((flags & 0x400) != 0)
        result.unmuted_video_count = [is readInt32];
    result.unmuted_video_limit = [is readInt32];
    result.version = [is readInt32];
    if ((flags & 0x10000) != 0)
        result.invite_link = [is readString];
    if ((flags & 0x100000) != 0)
        result.send_paid_messages_stars = [is readInt64];
    if ((flags & 0x200000) != 0)
    {
        result.default_send_as = OGTLPluginReadObject(is, environment, error);
        if (error != NULL && *error != NULL)
            return nil;
    }
    return result;
}

@end

#endif
