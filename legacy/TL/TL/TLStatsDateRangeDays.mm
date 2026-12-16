#import "TLStatsDateRangeDays.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLStatsDateRangeDays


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

@implementation TLStatsDateRangeDays$statsDateRangeDays : TLStatsDateRangeDays


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xb637edaf;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x93f82893;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsDateRangeDays$statsDateRangeDays *object = [[TLStatsDateRangeDays$statsDateRangeDays alloc] init];
    object.min_date = metaObject->getInt32((int32_t)0x5d407234);
    object.max_date = metaObject->getInt32((int32_t)0xf4d47b51);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.min_date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x5d407234, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.max_date;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf4d47b51, value));
    }
}


@end
