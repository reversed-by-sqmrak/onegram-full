#import "TLRPCmessages_getAdminsWithInvites.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"
#import "TLmessages_ChatAdminsWithInvites.h"

@implementation TLRPCmessages_getAdminsWithInvites


- (Class)responseClass
{
    return [TLmessages_ChatAdminsWithInvites class];
}

- (int)impliedResponseSignature
{
    return (int)0xb69b72d7;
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

@implementation TLRPCmessages_getAdminsWithInvites$messages_getAdminsWithInvites : TLRPCmessages_getAdminsWithInvites


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x3920e6ef;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x20741f5a;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCmessages_getAdminsWithInvites$messages_getAdminsWithInvites *object = [[TLRPCmessages_getAdminsWithInvites$messages_getAdminsWithInvites alloc] init];
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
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
}


@end
