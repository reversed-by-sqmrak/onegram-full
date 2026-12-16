#import "TLpremium_BoostsStatus.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLpremium_BoostsStatus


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

@implementation TLpremium_BoostsStatus$premium_boostsStatus : TLpremium_BoostsStatus


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x4959427a;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x7aa2581a;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLpremium_BoostsStatus$premium_boostsStatus *object = [[TLpremium_BoostsStatus$premium_boostsStatus alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.level = metaObject->getInt32((int32_t)0x7b632f04);
    object.current_level_boosts = metaObject->getInt32((int32_t)0xcd1f8297);
    object.boosts = metaObject->getInt32((int32_t)0x6969bc92);
    object.gift_boosts = metaObject->getInt32((int32_t)0x8cb8dd1a);
    object.next_level_boosts = metaObject->getInt32((int32_t)0x27e10231);
    object.premium_audience = metaObject->getObject((int32_t)0x66db7119);
    object.boost_url = metaObject->getString((int32_t)0x904ef2ac);
    object.prepaid_giveaways = metaObject->getArray((int32_t)0x76fd4d8b);
    object.my_boost_slots = metaObject->getArray((int32_t)0x85ea31ae);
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
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.level;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7b632f04, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.current_level_boosts;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xcd1f8297, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.boosts;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x6969bc92, value));
    }
    if (self.flags & (1 << 4))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.gift_boosts;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x8cb8dd1a, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.next_level_boosts;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x27e10231, value));
    }
    if (self.flags & (1 << 1))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.premium_audience;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x66db7119, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.boost_url;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x904ef2ac, value));
    }
    if (self.flags & (1 << 3))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.prepaid_giveaways;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x76fd4d8b, value));
    }
    if (self.flags & (1 << 2))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.my_boost_slots;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x85ea31ae, value));
    }
}


@end
