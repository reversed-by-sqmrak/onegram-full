#import "TLRPCphone_getGroupCallJoinAs.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"
#import "TLphone_JoinAsPeers.h"

@implementation TLRPCphone_getGroupCallJoinAs


- (Class)responseClass
{
    return [TLphone_JoinAsPeers class];
}

- (int)impliedResponseSignature
{
    return (int)0xafe5623f;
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

@implementation TLRPCphone_getGroupCallJoinAs$phone_getGroupCallJoinAs : TLRPCphone_getGroupCallJoinAs


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xef7c213a;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x9fc7153c;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_getGroupCallJoinAs$phone_getGroupCallJoinAs *object = [[TLRPCphone_getGroupCallJoinAs$phone_getGroupCallJoinAs alloc] init];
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
