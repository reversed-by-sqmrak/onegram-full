#import "TLStatsPercentValue.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLStatsPercentValue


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

@implementation TLStatsPercentValue$statsPercentValue : TLStatsPercentValue


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xcbce2fe0;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x70bc6c7a;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsPercentValue$statsPercentValue *object = [[TLStatsPercentValue$statsPercentValue alloc] init];
    object.part = metaObject->getDouble((int32_t)0x591983a0);
    object.total = metaObject->getDouble((int32_t)0x8265c81c);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveDouble;
        value.primitive.doubleValue = self.part;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x591983a0, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveDouble;
        value.primitive.doubleValue = self.total;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x8265c81c, value));
    }
}


@end
