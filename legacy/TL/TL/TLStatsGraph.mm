#import "TLStatsGraph.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLDataJSON.h"

@implementation TLStatsGraph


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

@implementation TLStatsGraph$statsGraph : TLStatsGraph


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x8ea464b6;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x29f5149b;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsGraph$statsGraph *object = [[TLStatsGraph$statsGraph alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.json = metaObject->getObject((int32_t)0x1d8023a7);
    object.zoom_token = metaObject->getString((int32_t)0xf6634a3a);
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
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.json;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x1d8023a7, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.zoom_token;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf6634a3a, value));
    }
}


@end

@implementation TLStatsGraph$statsGraphAsync : TLStatsGraph


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x4a27eb2d;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xc3e4ddf9;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsGraph$statsGraphAsync *object = [[TLStatsGraph$statsGraphAsync alloc] init];
    object.token = metaObject->getString((int32_t)0x1e8aa3f5);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.token;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x1e8aa3f5, value));
    }
}


@end

@implementation TLStatsGraph$statsGraphError : TLStatsGraph


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xbedc9822;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x95e3cfda;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLStatsGraph$statsGraphError *object = [[TLStatsGraph$statsGraphError alloc] init];
    object.error = metaObject->getString((int32_t)0xa0494afb);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.error;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xa0494afb, value));
    }
}


@end
