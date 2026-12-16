#import "OGTLPhoneJoinAsPeersParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLphone_JoinAsPeers.h"
#import "OGTLParserSupport.h"

@implementation OGTLPhoneJoinAsPeersParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError **)error
{
    TLphone_JoinAsPeers$phone_joinAsPeers *result = [[TLphone_JoinAsPeers$phone_joinAsPeers alloc] init];
    result.peers = OGTLPluginReadObjectVector(is, environment, error);
    if (error != NULL && *error != NULL)
        return nil;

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
