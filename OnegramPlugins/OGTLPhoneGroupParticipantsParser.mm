#import "OGTLPhoneGroupParticipantsParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLphone_GroupParticipants.h"
#import "OGTLParserSupport.h"

@implementation OGTLPhoneGroupParticipantsParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    TLphone_GroupParticipants$phone_groupParticipants *result = [[TLphone_GroupParticipants$phone_groupParticipants alloc] init];
    result.count = [is readInt32];
    result.participants = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.next_offset = [is readString];
    result.chats = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.users = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.version = [is readInt32];
    return result;
}

@end

#endif
