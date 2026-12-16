#import "OGTLGroupCallParticipantVideoSourceGroupParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLGroupCallParticipantVideoSourceGroup.h"
#import "OGTLParserSupport.h"

@implementation OGTLGroupCallParticipantVideoSourceGroupParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)__unused environment context:(TLSerializationContext *)__unused context error:(NSError **)__unused error
{
    TLGroupCallParticipantVideoSourceGroup$groupCallParticipantVideoSourceGroup *result = [[TLGroupCallParticipantVideoSourceGroup$groupCallParticipantVideoSourceGroup alloc] init];
    result.semantics = [is readString];
    result.sources = OGTLPluginReadIntegerVector(is, false);
    return result;
}

@end

#endif
