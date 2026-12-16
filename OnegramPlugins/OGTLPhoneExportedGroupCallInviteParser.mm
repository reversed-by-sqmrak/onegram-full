#import "OGTLPhoneExportedGroupCallInviteParser.h"

#if OG_PLUGINS_AVAILABLE

#import "TLphone_ExportedGroupCallInvite.h"
#import "OGTLParserSupport.h"

@implementation OGTLPhoneExportedGroupCallInviteParser

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)__unused environment context:(TLSerializationContext *)__unused context error:(NSError **)__unused error
{
    TLphone_ExportedGroupCallInvite$phone_exportedGroupCallInvite *result = [[TLphone_ExportedGroupCallInvite$phone_exportedGroupCallInvite alloc] init];
    result.link = [is readString];
    return result;
}

@end

#endif
