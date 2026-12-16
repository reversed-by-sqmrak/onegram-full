#import "TLRPCphone_toggleGroupCallSettings.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLUpdates.h"

@implementation TLRPCphone_toggleGroupCallSettings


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

@implementation TLRPCphone_toggleGroupCallSettings$phone_toggleGroupCallSettings : TLRPCphone_toggleGroupCallSettings


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x974392f2;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x2839b5c8;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_toggleGroupCallSettings$phone_toggleGroupCallSettings *object = [[TLRPCphone_toggleGroupCallSettings$phone_toggleGroupCallSettings alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
    object.join_muted = metaObject->getBool((int32_t)0x606d80);
    object.messages_enabled = metaObject->getBool((int32_t)0xeb8f3d56);
    object.send_paid_messages_stars = metaObject->getInt64((int32_t)0xf85263de);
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
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.join_muted;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x606d80, value));
    }
    if (self.flags & (1 << 2))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.messages_enabled;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xeb8f3d56, value));
    }
    if (self.flags & (1 << 3))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.send_paid_messages_stars;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf85263de, value));
    }
}


@end
