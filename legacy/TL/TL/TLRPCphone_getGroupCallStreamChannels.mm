#import "TLRPCphone_getGroupCallStreamChannels.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputGroupCall.h"
#import "TLphone_GroupCallStreamChannels.h"

@implementation TLRPCphone_getGroupCallStreamChannels


- (Class)responseClass
{
    return [TLphone_GroupCallStreamChannels class];
}

- (int)impliedResponseSignature
{
    return (int)0xd0e482b2;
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

@implementation TLRPCphone_getGroupCallStreamChannels$phone_getGroupCallStreamChannels : TLRPCphone_getGroupCallStreamChannels


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x1ab21940;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x2cb1a17c;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCphone_getGroupCallStreamChannels$phone_getGroupCallStreamChannels *object = [[TLRPCphone_getGroupCallStreamChannels$phone_getGroupCallStreamChannels alloc] init];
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
