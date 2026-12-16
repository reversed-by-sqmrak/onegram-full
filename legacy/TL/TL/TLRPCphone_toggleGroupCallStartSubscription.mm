#import "TLRPCphone_toggleGroupCallStartSubscription.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLUpdates.h"

@implementation TLRPCphone_toggleGroupCallStartSubscription


- (Class)responseClass
{
    return [TLUpdates class];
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

@implementation TLRPCphone_toggleGroupCallStartSubscription$phone_toggleGroupCallStartSubscription : TLRPCphone_toggleGroupCallStartSubscription


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x219c34e6;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xde24c9f2;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_toggleGroupCallStartSubscription$phone_toggleGroupCallStartSubscription *object = [[TLRPCphone_toggleGroupCallStartSubscription$phone_toggleGroupCallStartSubscription alloc] init];
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
    object.subscribed = metaObject->getBool((int32_t)0x44aa8bad);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.call;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd4cc3434, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.subscribed;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x44aa8bad, value));
    }
}


@end
