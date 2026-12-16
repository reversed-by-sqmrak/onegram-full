#import "OGTLPhoneGroupCallStreamChannelsParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLphone_GroupCallStreamChannels.h"
#import "OGTLParserSupport.h"

@implementation OGTLPhoneGroupCallStreamChannelsParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    TLphone_GroupCallStreamChannels$phone_groupCallStreamChannels *result = [[TLphone_GroupCallStreamChannels$phone_groupCallStreamChannels alloc] init];
    result.channels = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;
    return result;
}

@end

#endif
