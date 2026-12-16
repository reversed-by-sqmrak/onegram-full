#import "TLRPCphone_saveDefaultGroupCallJoinAs.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"

@implementation TLRPCphone_saveDefaultGroupCallJoinAs


- (Class)responseClass
{
    return [NSNumber class];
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

@implementation TLRPCphone_saveDefaultGroupCallJoinAs$phone_saveDefaultGroupCallJoinAs : TLRPCphone_saveDefaultGroupCallJoinAs


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x575e1f8c;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x53ca7011;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_saveDefaultGroupCallJoinAs$phone_saveDefaultGroupCallJoinAs *object = [[TLRPCphone_saveDefaultGroupCallJoinAs$phone_saveDefaultGroupCallJoinAs alloc] init];
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.join_as = metaObject->getObject((int32_t)0x2429d41c);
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
        value.nativeObject = self.join_as;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2429d41c, value));
    }
}


@end
