#import "TLRPCphone_leaveGroupCall.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLUpdates.h"

@implementation TLRPCphone_leaveGroupCall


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

@implementation TLRPCphone_leaveGroupCall$phone_leaveGroupCall : TLRPCphone_leaveGroupCall


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x500377f9;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xd95fe108;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_leaveGroupCall$phone_leaveGroupCall *object = [[TLRPCphone_leaveGroupCall$phone_leaveGroupCall alloc] init];
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
    object.source = metaObject->getInt32((int32_t)0xfa8e474a);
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
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.source;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xfa8e474a, value));
    }
}


@end
