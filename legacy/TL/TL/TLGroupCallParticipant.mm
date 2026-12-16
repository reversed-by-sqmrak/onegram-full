#import "TLGroupCallParticipant.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLPeer.h"

@implementation TLGroupCallParticipant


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

@implementation TLGroupCallParticipant$groupCallParticipant : TLGroupCallParticipant


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x2a3dc7ac;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x12c4c895;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLGroupCallParticipant$groupCallParticipant *object = [[TLGroupCallParticipant$groupCallParticipant alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.date = metaObject->getInt32((int32_t)0xb76958ba);
    object.active_date = metaObject->getInt32((int32_t)0x34490c3c);
    object.source = metaObject->getInt32((int32_t)0xfa8e474a);
    object.volume = metaObject->getInt32((int32_t)0x1caf8071);
    object.about = metaObject->getString((int32_t)0xdf4f0b19);
    object.raise_hand_rating = metaObject->getInt64((int32_t)0xdb8c29f4);
    object.video = metaObject->getObject((int32_t)0x2182fe3c);
    object.presentation = metaObject->getObject((int32_t)0xeeabfbf9);
    object.paid_stars_total = metaObject->getInt64((int32_t)0x4750ad60);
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
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb76958ba, value));
    }
    if (self.flags & (1 << 3))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.active_date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x34490c3c, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.source;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xfa8e474a, value));
    }
    if (self.flags & (1 << 7))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.volume;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x1caf8071, value));
    }
    if (self.flags & (1 << 11))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.about;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xdf4f0b19, value));
    }
    if (self.flags & (1 << 13))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.raise_hand_rating;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xdb8c29f4, value));
    }
    if (self.flags & (1 << 6))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.video;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2182fe3c, value));
    }
    if (self.flags & (1 << 14))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.presentation;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xeeabfbf9, value));
    }
    if (self.flags & (1 << 16))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.paid_stars_total;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x4750ad60, value));
    }
}


@end
