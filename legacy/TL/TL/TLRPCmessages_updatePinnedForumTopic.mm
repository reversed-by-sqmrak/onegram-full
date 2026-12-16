#import "TLRPCmessages_updatePinnedForumTopic.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"
#import "TLUpdates.h"

@implementation TLRPCmessages_updatePinnedForumTopic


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

@implementation TLRPCmessages_updatePinnedForumTopic$messages_updatePinnedForumTopic : TLRPCmessages_updatePinnedForumTopic


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x175df251;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x66c0417b;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCmessages_updatePinnedForumTopic$messages_updatePinnedForumTopic *object = [[TLRPCmessages_updatePinnedForumTopic$messages_updatePinnedForumTopic alloc] init];
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.topic_id = metaObject->getInt32((int32_t)0x94e705ec);
    object.pinned = metaObject->getBool((int32_t)0x9d7adfb1);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.peer;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9344c37d, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.topic_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x94e705ec, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.pinned;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9d7adfb1, value));
    }
}


@end
