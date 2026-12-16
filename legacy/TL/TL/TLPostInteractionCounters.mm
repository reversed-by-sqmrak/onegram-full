#import "TLPostInteractionCounters.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLPostInteractionCounters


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

@implementation TLPostInteractionCounters$postInteractionCountersMessage : TLPostInteractionCounters


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xe7058e7f;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xcc2802a2;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLPostInteractionCounters$postInteractionCountersMessage *object = [[TLPostInteractionCounters$postInteractionCountersMessage alloc] init];
    object.msg_id = metaObject->getInt32((int32_t)0xf1cc383f);
    object.views = metaObject->getInt32((int32_t)0xe59deddf);
    object.forwards = metaObject->getInt32((int32_t)0x4b74fcd5);
    object.reactions = metaObject->getInt32((int32_t)0xfba6d409);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.msg_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf1cc383f, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.views;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xe59deddf, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.forwards;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x4b74fcd5, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.reactions;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xfba6d409, value));
    }
}


@end

@implementation TLPostInteractionCounters$postInteractionCountersStory : TLPostInteractionCounters


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x8a480e27;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x4248700d;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLPostInteractionCounters$postInteractionCountersStory *object = [[TLPostInteractionCounters$postInteractionCountersStory alloc] init];
    object.story_id = metaObject->getInt32((int32_t)0xdf4101a0);
    object.views = metaObject->getInt32((int32_t)0xe59deddf);
    object.forwards = metaObject->getInt32((int32_t)0x4b74fcd5);
    object.reactions = metaObject->getInt32((int32_t)0xfba6d409);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.story_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xdf4101a0, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.views;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xe59deddf, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.forwards;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x4b74fcd5, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.reactions;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xfba6d409, value));
    }
}


@end
