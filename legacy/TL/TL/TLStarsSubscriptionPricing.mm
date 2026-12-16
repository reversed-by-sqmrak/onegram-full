#import "TLStarsSubscriptionPricing.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLStarsSubscriptionPricing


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

@implementation TLStarsSubscriptionPricing$starsSubscriptionPricing : TLStarsSubscriptionPricing


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x5416d58;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x2fad64fe;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStarsSubscriptionPricing$starsSubscriptionPricing *object = [[TLStarsSubscriptionPricing$starsSubscriptionPricing alloc] init];
    object.period = metaObject->getInt32((int32_t)0xc19ffb71);
    object.amount = metaObject->getInt64((int32_t)0x5d37edaf);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.period;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc19ffb71, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.amount;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x5d37edaf, value));
    }
}


@end
