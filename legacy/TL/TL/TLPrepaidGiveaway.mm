#import "TLPrepaidGiveaway.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLPrepaidGiveaway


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

@implementation TLPrepaidGiveaway$prepaidGiveaway : TLPrepaidGiveaway


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xb2539d54;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xd0e285e7;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLPrepaidGiveaway$prepaidGiveaway *object = [[TLPrepaidGiveaway$prepaidGiveaway alloc] init];
    object.n_id = metaObject->getInt64((int32_t)0x7a5601fb);
    object.months = metaObject->getInt32((int32_t)0xc3f6b2eb);
    object.quantity = metaObject->getInt32((int32_t)0x2111ad5c);
    object.date = metaObject->getInt32((int32_t)0xb76958ba);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.n_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7a5601fb, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.months;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc3f6b2eb, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.quantity;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2111ad5c, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb76958ba, value));
    }
}


@end

@implementation TLPrepaidGiveaway$prepaidStarsGiveaway : TLPrepaidGiveaway


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x9a9d77e0;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xed5387c;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLPrepaidGiveaway$prepaidStarsGiveaway *object = [[TLPrepaidGiveaway$prepaidStarsGiveaway alloc] init];
    object.n_id = metaObject->getInt64((int32_t)0x7a5601fb);
    object.stars = metaObject->getInt64((int32_t)0x701c16a6);
    object.quantity = metaObject->getInt32((int32_t)0x2111ad5c);
    object.boosts = metaObject->getInt32((int32_t)0x6969bc92);
    object.date = metaObject->getInt32((int32_t)0xb76958ba);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.n_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7a5601fb, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.stars;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x701c16a6, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.quantity;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2111ad5c, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.boosts;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x6969bc92, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb76958ba, value));
    }
}


@end
