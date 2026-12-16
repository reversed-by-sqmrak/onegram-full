#import "TLRPCphone_editGroupCallParticipant.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLInputPeer.h"
#import "TLUpdates.h"

@implementation TLRPCphone_editGroupCallParticipant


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

@implementation TLRPCphone_editGroupCallParticipant$phone_editGroupCallParticipant : TLRPCphone_editGroupCallParticipant


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xa5273abf;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x59fc7a4f;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_editGroupCallParticipant$phone_editGroupCallParticipant *object = [[TLRPCphone_editGroupCallParticipant$phone_editGroupCallParticipant alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
    object.participant = metaObject->getObject((int32_t)0x837816d4);
    object.muted = metaObject->getBool((int32_t)0x26e564e6);
    object.volume = metaObject->getInt32((int32_t)0x1caf8071);
    object.raise_hand = metaObject->getBool((int32_t)0xd9d78515);
    object.video_stopped = metaObject->getBool((int32_t)0x13ba7901);
    object.video_paused = metaObject->getBool((int32_t)0xa0519f9c);
    object.presentation_paused = metaObject->getBool((int32_t)0xb101d3ab);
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
        value.nativeObject = self.participant;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x837816d4, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.muted;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x26e564e6, value));
    }
    if (self.flags & (1 << 1))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.volume;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x1caf8071, value));
    }
    if (self.flags & (1 << 2))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.raise_hand;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd9d78515, value));
    }
    if (self.flags & (1 << 3))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.video_stopped;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x13ba7901, value));
    }
    if (self.flags & (1 << 4))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.video_paused;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xa0519f9c, value));
    }
    if (self.flags & (1 << 5))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.presentation_paused;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb101d3ab, value));
    }
}


@end
