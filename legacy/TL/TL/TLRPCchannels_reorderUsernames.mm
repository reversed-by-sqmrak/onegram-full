#import "TLRPCchannels_reorderUsernames.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"

@implementation TLRPCchannels_reorderUsernames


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

@implementation TLRPCchannels_reorderUsernames$channels_reorderUsernames : TLRPCchannels_reorderUsernames


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xb45ced1d;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xd51eae94;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCchannels_reorderUsernames$channels_reorderUsernames *object = [[TLRPCchannels_reorderUsernames$channels_reorderUsernames alloc] init];
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
    object.order = metaObject->getArray((int32_t)0x40fe6817);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.channel;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xe11f3d41, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.order;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x40fe6817, value));
    }
}


@end
