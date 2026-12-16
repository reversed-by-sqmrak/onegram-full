#import "TLRPCmessages_editChatCreator.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputCheckPasswordSRP.h"
#import "TLInputPeer.h"
#import "TLInputUser.h"
#import "TLUpdates.h"

@implementation TLRPCmessages_editChatCreator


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

@implementation TLRPCmessages_editChatCreator$messages_editChatCreator : TLRPCmessages_editChatCreator


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xf743b857;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xf6bda63f;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCmessages_editChatCreator$messages_editChatCreator *object = [[TLRPCmessages_editChatCreator$messages_editChatCreator alloc] init];
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.user_id = metaObject->getObject((int32_t)0xafdf4073);
    object.password = metaObject->getObject((int32_t)0x5aa034f2);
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
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.user_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xafdf4073, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.password;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x5aa034f2, value));
    }
}


@end
