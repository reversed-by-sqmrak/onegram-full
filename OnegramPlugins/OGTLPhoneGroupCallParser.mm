#import "OGTLPhoneGroupCallParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLphone_GroupCall.h"
#import "OGTLParserSupport.h"

@implementation OGTLPhoneGroupCallParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    TLphone_GroupCall$phone_groupCall *result = [[TLphone_GroupCall$phone_groupCall alloc] init];
    result.call = OGTLPluginReadObject(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.participants = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.participants_next_offset = [is readString];
    result.chats = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.users = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    return result;
}

@end

#endif
