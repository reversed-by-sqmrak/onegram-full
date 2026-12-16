#import "TLRPCstats_getMegagroupStats.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"
#import "TLstats_MegagroupStats.h"

@implementation TLRPCstats_getMegagroupStats


- (Class)responseClass
{
    return [TLstats_MegagroupStats class];
}

- (int)impliedResponseSignature
{
    return (int)0xef7ff916;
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

@implementation TLRPCstats_getMegagroupStats$stats_getMegagroupStats : TLRPCstats_getMegagroupStats


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xdcdf8607;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x7cfa2bdc;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCstats_getMegagroupStats$stats_getMegagroupStats *object = [[TLRPCstats_getMegagroupStats$stats_getMegagroupStats alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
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
        value.nativeObject = self.channel;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xe11f3d41, value));
    }
}


@end
