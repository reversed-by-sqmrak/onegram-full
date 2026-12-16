#import "TLRPCphone_exportGroupCallInvite.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLphone_ExportedGroupCallInvite.h"

@implementation TLRPCphone_exportGroupCallInvite


- (Class)responseClass
{
    return [TLphone_ExportedGroupCallInvite class];
}

- (int)impliedResponseSignature
{
    return (int)0x204bd158;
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

@implementation TLRPCphone_exportGroupCallInvite$phone_exportGroupCallInvite : TLRPCphone_exportGroupCallInvite


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xe6aa647f;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x4b515b27;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_exportGroupCallInvite$phone_exportGroupCallInvite *object = [[TLRPCphone_exportGroupCallInvite$phone_exportGroupCallInvite alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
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
}


@end
