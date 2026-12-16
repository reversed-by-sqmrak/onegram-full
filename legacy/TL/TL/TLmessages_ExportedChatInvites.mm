#import "TLmessages_ExportedChatInvites.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLmessages_ExportedChatInvites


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

@implementation TLmessages_ExportedChatInvites$messages_exportedChatInvites : TLmessages_ExportedChatInvites


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xbdc62dcc;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x59387cb;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLmessages_ExportedChatInvites$messages_exportedChatInvites *object = [[TLmessages_ExportedChatInvites$messages_exportedChatInvites alloc] init];
    object.count = metaObject->getInt32((int32_t)0x5fa6aa74);
    object.invites = metaObject->getArray((int32_t)0x76c7836);
    object.users = metaObject->getArray((int32_t)0x933e5ff3);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.count;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x5fa6aa74, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.invites;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x76c7836, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.users;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x933e5ff3, value));
    }
}


@end
