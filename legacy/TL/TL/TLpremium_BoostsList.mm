#import "TLpremium_BoostsList.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLpremium_BoostsList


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

@implementation TLpremium_BoostsList$premium_boostsList : TLpremium_BoostsList


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x86f8613c;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xb41fd006;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLpremium_BoostsList$premium_boostsList *object = [[TLpremium_BoostsList$premium_boostsList alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.count = metaObject->getInt32((int32_t)0x5fa6aa74);
    object.boosts = metaObject->getArray((int32_t)0x6969bc92);
    object.next_offset = metaObject->getString((int32_t)0x873f1f36);
    object.users = metaObject->getArray((int32_t)0x933e5ff3);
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
        value.primitive.int32Value = self.count;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x5fa6aa74, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.boosts;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x6969bc92, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.next_offset;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x873f1f36, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.users;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x933e5ff3, value));
    }
}


@end
