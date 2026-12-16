#import "TLStatsGroupTopPoster.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLStatsGroupTopPoster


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

@implementation TLStatsGroupTopPoster$statsGroupTopPoster : TLStatsGroupTopPoster


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x9d04af9b;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x942f242c;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsGroupTopPoster$statsGroupTopPoster *object = [[TLStatsGroupTopPoster$statsGroupTopPoster alloc] init];
    object.user_id = metaObject->getInt64((int32_t)0xafdf4073);
    object.messages = metaObject->getInt32((int32_t)0x8c97b94f);
    object.avg_chars = metaObject->getInt32((int32_t)0x916aaf56);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.user_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xafdf4073, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.messages;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x8c97b94f, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.avg_chars;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x916aaf56, value));
    }
}


@end
