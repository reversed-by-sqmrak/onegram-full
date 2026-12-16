#import "TLRPCmessages_setChatAvailableReactions.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLChatReactions.h"
#import "TLInputPeer.h"
#import "TLUpdates.h"

@implementation TLRPCmessages_setChatAvailableReactions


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

@implementation TLRPCmessages_setChatAvailableReactions$messages_setChatAvailableReactions : TLRPCmessages_setChatAvailableReactions


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x864b2581;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x57c93d1a;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCmessages_setChatAvailableReactions$messages_setChatAvailableReactions *object = [[TLRPCmessages_setChatAvailableReactions$messages_setChatAvailableReactions alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.available_reactions = metaObject->getObject((int32_t)0x90f293d5);
    object.reactions_limit = metaObject->getInt32((int32_t)0xf5c511c4);
    object.paid_enabled = metaObject->getBool((int32_t)0x1c499486);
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
        value.nativeObject = self.peer;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9344c37d, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.available_reactions;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x90f293d5, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.reactions_limit;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf5c511c4, value));
    }
    if (self.flags & (1 << 1))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.paid_enabled;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x1c499486, value));
    }
}


@end
