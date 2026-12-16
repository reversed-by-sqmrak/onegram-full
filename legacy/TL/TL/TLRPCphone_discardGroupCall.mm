#import "TLRPCphone_discardGroupCall.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLUpdates.h"

@implementation TLRPCphone_discardGroupCall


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

@implementation TLRPCphone_discardGroupCall$phone_discardGroupCall : TLRPCphone_discardGroupCall


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x7a777135;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x88d6f4;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_discardGroupCall$phone_discardGroupCall *object = [[TLRPCphone_discardGroupCall$phone_discardGroupCall alloc] init];
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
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
}


@end
