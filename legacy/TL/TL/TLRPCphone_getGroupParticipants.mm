#import "TLRPCphone_getGroupParticipants.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLphone_GroupParticipants.h"

@implementation TLRPCphone_getGroupParticipants


- (Class)responseClass
{
    return [TLphone_GroupParticipants class];
}

- (int)impliedResponseSignature
{
    return (int)0xf47751b6;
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

@implementation TLRPCphone_getGroupParticipants$phone_getGroupParticipants : TLRPCphone_getGroupParticipants


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xc558d8ab;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x7ce4288c;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_getGroupParticipants$phone_getGroupParticipants *object = [[TLRPCphone_getGroupParticipants$phone_getGroupParticipants alloc] init];
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
    object.ids = metaObject->getArray((int32_t)0x3bfd4d37);
    object.sources = metaObject->getArray((int32_t)0x7392958);
    object.offset = metaObject->getString((int32_t)0xfc56269);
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
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.ids;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x3bfd4d37, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.sources;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7392958, value));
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
