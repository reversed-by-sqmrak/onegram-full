#import "OGTLGroupCallStreamChannelParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLGroupCallStreamChannel.h"
#import "OGTLParserSupport.h"

@implementation OGTLGroupCallStreamChannelParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)__unused environment context:(TLSerializationContext *)__unused context error:(NSError **)__unused error
{
    TLGroupCallStreamChannel$groupCallStreamChannel *result = [[TLGroupCallStreamChannel$groupCallStreamChannel alloc] init];
    result.channel = [is readInt32];
    result.scale = [is readInt32];
    result.last_timestamp_ms = [is readInt64];
    return result;
}

@end

#endif
