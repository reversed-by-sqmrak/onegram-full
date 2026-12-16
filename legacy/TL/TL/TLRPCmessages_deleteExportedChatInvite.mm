#import "TLRPCmessages_deleteExportedChatInvite.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"

@implementation TLRPCmessages_deleteExportedChatInvite


- (Class)responseClass
{
    return [NSNumber class];
}

- (int)impliedResponseSignature
{
    return 0;
}

- (int)layerVersion
{
    return 233;
}

- (int32_t)TLconstructorSignature
{
    return 0;
}

- (int32_t)TLconstructorName
{
    return 0;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)__unused metaObject
{
    return nil;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}


@end

@implementation TLRPCmessages_deleteExportedChatInvite$messages_deleteExportedChatInvite : TLRPCmessages_deleteExportedChatInvite


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xd464a42b;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xbfbc0f11;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCmessages_deleteExportedChatInvite$messages_deleteExportedChatInvite *object = [[TLRPCmessages_deleteExportedChatInvite$messages_deleteExportedChatInvite alloc] init];
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.link = metaObject->getString((int32_t)0xc58224f9);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.peer;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9344c37d, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.link;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc58224f9, value));
    }
}


@end
