#import "OGTLUpdateGroupCallParticipantsParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLUpdate.h"
#import "OGTLParserSupport.h"

@implementation OGTLUpdateGroupCallParticipantsParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    TLUpdate$updateGroupCallParticipants *result = [[TLUpdate$updateGroupCallParticipants alloc] init];
    result.call = OGTLPluginReadObject(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.participants = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

    result.version = [is readInt32];
    return result;
}

@end

#endif
