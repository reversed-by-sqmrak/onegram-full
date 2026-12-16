#import "OGTLGroupCallParticipantParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLGroupCallParticipant.h"
#import "OGTLParserSupport.h"

@implementation OGTLGroupCallParticipantParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    TLGroupCallParticipant$groupCallParticipant *result = [[TLGroupCallParticipant$groupCallParticipant alloc] init];
    int32_t flags = [is readInt32];
    result.flags = flags;

    result.peer = OGTLPluginReadObject(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.date = [is readInt32];
    if ((flags & 8) != 0)
        result.active_date = [is readInt32];
    result.source = [is readInt32];
    if ((flags & 0x80) != 0)
        result.volume = [is readInt32];
    if ((flags & 0x800) != 0)
        result.about = [is readString];
    if ((flags & 0x2000) != 0)
        result.raise_hand_rating = [is readInt64];
    if ((flags & 0x40) != 0)
    {
        result.video = OGTLPluginReadObject(is, environment, error);
        if (error != NULL && *error != NULL)
            return nil;
    }
    if ((flags & 0x4000) != 0)
    {
        result.presentation = OGTLPluginReadObject(is, environment, error);
        if (error != NULL && *error != NULL)
            return nil;
    }
    if (signature == 708691884 && (flags & 0x10000) != 0)
        result.paid_stars_total = [is readInt64];
    return result;
}

@end

#endif
