#import "TLStatsGroupTopAdmin.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLStatsGroupTopAdmin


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

@implementation TLStatsGroupTopAdmin$statsGroupTopAdmin : TLStatsGroupTopAdmin


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xd7584c87;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x88c5335f;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsGroupTopAdmin$statsGroupTopAdmin *object = [[TLStatsGroupTopAdmin$statsGroupTopAdmin alloc] init];
    object.user_id = metaObject->getInt64((int32_t)0xafdf4073);
    object.deleted = metaObject->getInt32((int32_t)0x5eefff21);
    object.kicked = metaObject->getInt32((int32_t)0x3c9cf6e6);
    object.banned = metaObject->getInt32((int32_t)0x6a383908);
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
        value.primitive.int32Value = self.deleted;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x5eefff21, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.kicked;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x3c9cf6e6, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.banned;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x6a383908, value));
    }
}


@end
