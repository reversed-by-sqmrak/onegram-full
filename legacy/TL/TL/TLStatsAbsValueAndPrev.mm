#import "TLStatsAbsValueAndPrev.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLStatsAbsValueAndPrev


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

@implementation TLStatsAbsValueAndPrev$statsAbsValueAndPrev : TLStatsAbsValueAndPrev


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xcb43acde;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x48e775bb;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsAbsValueAndPrev$statsAbsValueAndPrev *object = [[TLStatsAbsValueAndPrev$statsAbsValueAndPrev alloc] init];
    object.current = metaObject->getDouble((int32_t)0x4f40db43);
    object.previous = metaObject->getDouble((int32_t)0x34505af2);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveDouble;
        value.primitive.doubleValue = self.current;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x4f40db43, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveDouble;
        value.primitive.doubleValue = self.previous;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x34505af2, value));
    }
}


@end
