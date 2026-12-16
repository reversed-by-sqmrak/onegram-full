#import "TLRPCmessages_getExportedChatInvites.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"
#import "TLInputUser.h"
#import "TLmessages_ExportedChatInvites.h"

@implementation TLRPCmessages_getExportedChatInvites


- (Class)responseClass
{
    return [TLmessages_ExportedChatInvites class];
}

- (int)impliedResponseSignature
{
    return (int)0xbdc62dcc;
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

@implementation TLRPCmessages_getExportedChatInvites$messages_getExportedChatInvites : TLRPCmessages_getExportedChatInvites


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xa2b5a3f6;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xa8ac646a;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCmessages_getExportedChatInvites$messages_getExportedChatInvites *object = [[TLRPCmessages_getExportedChatInvites$messages_getExportedChatInvites alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.admin_id = metaObject->getObject((int32_t)0xdf3d1ee7);
    object.offset_date = metaObject->getInt32((int32_t)0xe37adfc2);
    object.offset_link = metaObject->getString((int32_t)0x777df5db);
    object.limit = metaObject->getInt32((int32_t)0xb8433fca);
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
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.admin_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xdf3d1ee7, value));
    }
    if (self.flags & (1 << 2))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.offset_date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xe37adfc2, value));
    }
    if (self.flags & (1 << 2))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.offset_link;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x777df5db, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.limit;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb8433fca, value));
    }
}


@end
