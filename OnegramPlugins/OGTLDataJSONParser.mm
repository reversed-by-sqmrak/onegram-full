#import "OGTLDataJSONParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLDataJSON.h"
#import "OGTLParserSupport.h"

@implementation OGTLDataJSONParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)__unused environment context:(TLSerializationContext *)__unused context error:(NSError **)__unused error
{
    TLDataJSON$dataJSON *result = [[TLDataJSON$dataJSON alloc] init];
    result.data = [is readString];
    return result;
}

@end

#endif
