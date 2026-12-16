#import "TLRPCmessages_deleteTopicHistory.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"
#import "TLmessages_AffectedHistory.h"

@implementation TLRPCmessages_deleteTopicHistory


- (Class)responseClass
{
    return [TLmessages_AffectedHistory class];
}

- (int)impliedResponseSignature
{
    return (int)0xb45c69d1;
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

@implementation TLRPCmessages_deleteTopicHistory$messages_deleteTopicHistory : TLRPCmessages_deleteTopicHistory


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xd2816f10;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x8ba00410;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCmessages_deleteTopicHistory$messages_deleteTopicHistory *object = [[TLRPCmessages_deleteTopicHistory$messages_deleteTopicHistory alloc] init];
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.top_msg_id = metaObject->getInt32((int32_t)0xa751959);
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
        value.primitive.int32Value = self.top_msg_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xa751959, value));
    }
}


@end
