#import "TLStatsGroupTopInviter.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLStatsGroupTopInviter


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

@implementation TLStatsGroupTopInviter$statsGroupTopInviter : TLStatsGroupTopInviter


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x535f779d;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x4179e7b7;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsGroupTopInviter$statsGroupTopInviter *object = [[TLStatsGroupTopInviter$statsGroupTopInviter alloc] init];
    object.user_id = metaObject->getInt64((int32_t)0xafdf4073);
    object.invitations = metaObject->getInt32((int32_t)0x275b38b5);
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
        value.primitive.int32Value = self.invitations;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x275b38b5, value));
    }
}


@end
