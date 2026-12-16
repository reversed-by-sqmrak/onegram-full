#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>
#import "OGTLManualParser.h"

@interface OGTLGroupCallParticipantVideoSourceGroupParser : OGTLManualParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)context error:(NSError **)error;

@end

#endif
