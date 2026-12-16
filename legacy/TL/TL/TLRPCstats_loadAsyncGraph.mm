#import "TLRPCstats_loadAsyncGraph.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLStatsGraph.h"

@implementation TLRPCstats_loadAsyncGraph


- (Class)responseClass
{
    return [TLStatsGraph class];
}

- (int)impliedResponseSignature
{
    return 0;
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

@implementation TLRPCstats_loadAsyncGraph$stats_loadAsyncGraph : TLRPCstats_loadAsyncGraph


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x621d5fa0;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xa7a22cf7;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCstats_loadAsyncGraph$stats_loadAsyncGraph *object = [[TLRPCstats_loadAsyncGraph$stats_loadAsyncGraph alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.token = metaObject->getString((int32_t)0x1e8aa3f5);
    object.x = metaObject->getInt64((int32_t)0x274fb0c3);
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
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.token;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x1e8aa3f5, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.x;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x274fb0c3, value));
    }
}


@end
