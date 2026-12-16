#import "TLRPCstats_getMessagePublicForwards.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"
#import "TLstats_PublicForwards.h"

@implementation TLRPCstats_getMessagePublicForwards


- (Class)responseClass
{
    return [TLstats_PublicForwards class];
}

- (int)impliedResponseSignature
{
    return (int)0x93037e20;
}

- (int)layerVersion
{
    return 233;
}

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

@implementation TLRPCstats_getMessagePublicForwards$stats_getMessagePublicForwards : TLRPCstats_getMessagePublicForwards


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x5f150144;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x459819e9;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCstats_getMessagePublicForwards$stats_getMessagePublicForwards *object = [[TLRPCstats_getMessagePublicForwards$stats_getMessagePublicForwards alloc] init];
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
    object.msg_id = metaObject->getInt32((int32_t)0xf1cc383f);
    object.offset = metaObject->getString((int32_t)0xfc56269);
    object.limit = metaObject->getInt32((int32_t)0xb8433fca);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.channel;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xe11f3d41, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.msg_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf1cc383f, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.offset;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xfc56269, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.limit;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb8433fca, value));
    }
}


@end
