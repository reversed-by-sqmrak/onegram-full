#import "TLRPCphone_startScheduledGroupCall.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLUpdates.h"

@implementation TLRPCphone_startScheduledGroupCall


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

@implementation TLRPCphone_startScheduledGroupCall$phone_startScheduledGroupCall : TLRPCphone_startScheduledGroupCall


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x5680e342;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xff3f7171;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_startScheduledGroupCall$phone_startScheduledGroupCall *object = [[TLRPCphone_startScheduledGroupCall$phone_startScheduledGroupCall alloc] init];
    object.call = metaObject->getObject((int32_t)0xd4cc3434);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.call;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd4cc3434, value));
    }
}


@end
