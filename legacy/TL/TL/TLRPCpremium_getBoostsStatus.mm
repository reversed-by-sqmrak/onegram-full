#import "TLRPCpremium_getBoostsStatus.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"
#import "TLpremium_BoostsStatus.h"

@implementation TLRPCpremium_getBoostsStatus


- (Class)responseClass
{
    return [TLpremium_BoostsStatus class];
}

- (int)impliedResponseSignature
{
    return (int)0x4959427a;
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

@implementation TLRPCpremium_getBoostsStatus$premium_getBoostsStatus : TLRPCpremium_getBoostsStatus


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x42f1f61;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xa56e56e1;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCpremium_getBoostsStatus$premium_getBoostsStatus *object = [[TLRPCpremium_getBoostsStatus$premium_getBoostsStatus alloc] init];
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.peer;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9344c37d, value));
    }
}


@end
