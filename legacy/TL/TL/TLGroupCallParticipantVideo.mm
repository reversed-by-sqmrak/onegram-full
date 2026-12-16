#import "TLGroupCallParticipantVideo.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLGroupCallParticipantVideo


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

@implementation TLGroupCallParticipantVideo$groupCallParticipantVideo : TLGroupCallParticipantVideo


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x67753ac8;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x6a9a1330;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLGroupCallParticipantVideo$groupCallParticipantVideo *object = [[TLGroupCallParticipantVideo$groupCallParticipantVideo alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.endpoint = metaObject->getString((int32_t)0x922f859d);
    object.source_groups = metaObject->getArray((int32_t)0x2879eb6c);
    object.audio_source = metaObject->getInt32((int32_t)0x17f01b6b);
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
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.endpoint;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x922f859d, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.source_groups;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2879eb6c, value));
    }
    if (self.flags & (1 << 1))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.audio_source;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x17f01b6b, value));
    }
}


@end
