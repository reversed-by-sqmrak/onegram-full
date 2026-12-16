#import "OGTLUpdateGroupCallConnectionParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLUpdate.h"
#import "OGTLParserSupport.h"

@implementation OGTLUpdateGroupCallConnectionParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    TLUpdate$updateGroupCallConnection *result = [[TLUpdate$updateGroupCallConnection alloc] init];
    result.flags = [is readInt32];
    result.params = OGTLPluginReadObject(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;
    return result;
}

@end

#endif
