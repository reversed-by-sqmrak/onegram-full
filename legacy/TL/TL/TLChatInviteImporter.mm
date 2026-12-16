#import "TLChatInviteImporter.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLChatInviteImporter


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

@implementation TLChatInviteImporter$chatInviteImporter : TLChatInviteImporter


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x8c5adfd9;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x3322e225;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLChatInviteImporter$chatInviteImporter *object = [[TLChatInviteImporter$chatInviteImporter alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.user_id = metaObject->getInt64((int32_t)0xafdf4073);
    object.date = metaObject->getInt32((int32_t)0xb76958ba);
    object.about = metaObject->getString((int32_t)0xdf4f0b19);
    object.approved_by = metaObject->getInt64((int32_t)0x7992f039);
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
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.user_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xafdf4073, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb76958ba, value));
    }
    if (self.flags & (1 << 2))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.about;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xdf4f0b19, value));
    }
    if (self.flags & (1 << 1))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.approved_by;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7992f039, value));
    }
}


@end
