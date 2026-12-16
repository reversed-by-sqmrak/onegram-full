#import "TLRPCmessages_editExportedChatInvite.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"
#import "TLmessages_ExportedChatInvite.h"

@implementation TLRPCmessages_editExportedChatInvite


- (Class)responseClass
{
    return [TLmessages_ExportedChatInvite class];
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

@implementation TLRPCmessages_editExportedChatInvite$messages_editExportedChatInvite : TLRPCmessages_editExportedChatInvite


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xbdca2f75;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xafe572f9;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCmessages_editExportedChatInvite$messages_editExportedChatInvite *object = [[TLRPCmessages_editExportedChatInvite$messages_editExportedChatInvite alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.link = metaObject->getString((int32_t)0xc58224f9);
    object.expire_date = metaObject->getInt32((int32_t)0x65ecd48a);
    object.usage_limit = metaObject->getInt32((int32_t)0x2e51f385);
    object.request_needed = metaObject->getBool((int32_t)0x1ef676be);
    object.title = metaObject->getString((int32_t)0xcdebf414);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.flags;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x81915c23, value));
    }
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
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.expire_date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x65ecd48a, value));
    }
    if (self.flags & (1 << 1))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.usage_limit;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2e51f385, value));
    }
    if (self.flags & (1 << 3))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.request_needed;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x1ef676be, value));
    }
    if (self.flags & (1 << 4))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.title;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xcdebf414, value));
    }
}


@end
