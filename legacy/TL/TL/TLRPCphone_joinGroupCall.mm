#import "TLRPCphone_joinGroupCall.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLDataJSON.h"
#import "TLInputGroupCall.h"
#import "TLInputPeer.h"
#import "TLUpdates.h"

@implementation TLRPCphone_joinGroupCall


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

@implementation TLRPCphone_joinGroupCall$phone_joinGroupCall : TLRPCphone_joinGroupCall


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x8fb53057;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x7749da89;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_joinGroupCall$phone_joinGroupCall *object = [[TLRPCphone_joinGroupCall$phone_joinGroupCall alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
    object.join_as = metaObject->getObject((int32_t)0x2429d41c);
    object.invite_hash = metaObject->getString((int32_t)0xba406a70);
    object.public_key = metaObject->getObject((int32_t)0x2f97cb8a);
    object.block = metaObject->getBytes((int32_t)0xd77bd236);
    object.params = metaObject->getObject((int32_t)0xb58ba8a1);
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
        value.nativeObject = self.call;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd4cc3434, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.join_as;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2429d41c, value));
    }
    if (self.flags & (1 << 1))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.invite_hash;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xba406a70, value));
    }
    if (self.flags & (1 << 3))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.public_key;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2f97cb8a, value));
    }
    if (self.flags & (1 << 3))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeBytes;
        value.nativeObject = self.block;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd77bd236, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.params;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb58ba8a1, value));
    }
}


@end
