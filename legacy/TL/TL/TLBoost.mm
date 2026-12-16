#import "TLBoost.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLBoost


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

@implementation TLBoost$boost : TLBoost


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x4b3e14d6;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xdb233666;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLBoost$boost *object = [[TLBoost$boost alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.n_id = metaObject->getString((int32_t)0x7a5601fb);
    object.user_id = metaObject->getInt64((int32_t)0xafdf4073);
    object.giveaway_msg_id = metaObject->getInt32((int32_t)0xa77de6f5);
    object.date = metaObject->getInt32((int32_t)0xb76958ba);
    object.expires = metaObject->getInt32((int32_t)0x4743fb6b);
    object.used_gift_slug = metaObject->getString((int32_t)0x16d211e5);
    object.multiplier = metaObject->getInt32((int32_t)0xd0c27929);
    object.stars = metaObject->getInt64((int32_t)0x701c16a6);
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
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.n_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7a5601fb, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.user_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xafdf4073, value));
    }
    if (self.flags & (1 << 2))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.giveaway_msg_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xa77de6f5, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb76958ba, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.expires;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x4743fb6b, value));
    }
    if (self.flags & (1 << 4))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.used_gift_slug;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x16d211e5, value));
    }
    if (self.flags & (1 << 5))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.multiplier;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd0c27929, value));
    }
    if (self.flags & (1 << 6))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.stars;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x701c16a6, value));
    }
}


@end
