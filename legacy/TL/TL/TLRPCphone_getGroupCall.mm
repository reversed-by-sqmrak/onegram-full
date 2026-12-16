#import "TLRPCphone_getGroupCall.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLphone_GroupCall.h"

@implementation TLRPCphone_getGroupCall


- (Class)responseClass
{
    return [TLphone_GroupCall class];
}

- (int)impliedResponseSignature
{
    return (int)0x9e727aad;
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

@implementation TLRPCphone_getGroupCall$phone_getGroupCall : TLRPCphone_getGroupCall


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x41845db;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xaf126e24;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_getGroupCall$phone_getGroupCall *object = [[TLRPCphone_getGroupCall$phone_getGroupCall alloc] init];
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
    object.limit = metaObject->getInt32((int32_t)0xb8433fca);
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
        value.primitive.int32Value = self.limit;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb8433fca, value));
    }
}


@end
