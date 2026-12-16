#import "TLGroupCallStreamChannel.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLGroupCallStreamChannel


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

@implementation TLGroupCallStreamChannel$groupCallStreamChannel : TLGroupCallStreamChannel


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x80eb48af;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xd49ab5ba;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLGroupCallStreamChannel$groupCallStreamChannel *object = [[TLGroupCallStreamChannel$groupCallStreamChannel alloc] init];
    object.channel = metaObject->getInt32((int32_t)0xe11f3d41);
    object.scale = metaObject->getInt32((int32_t)0xf63dc96);
    object.last_timestamp_ms = metaObject->getInt64((int32_t)0x6398c623);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.channel;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xe11f3d41, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.scale;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf63dc96, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.last_timestamp_ms;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x6398c623, value));
    }
}


@end
