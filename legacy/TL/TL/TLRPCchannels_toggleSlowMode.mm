#import "TLRPCchannels_toggleSlowMode.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"
#import "TLUpdates.h"

@implementation TLRPCchannels_toggleSlowMode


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

@implementation TLRPCchannels_toggleSlowMode$channels_toggleSlowMode : TLRPCchannels_toggleSlowMode


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xedd49ef0;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x1c306d90;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCchannels_toggleSlowMode$channels_toggleSlowMode *object = [[TLRPCchannels_toggleSlowMode$channels_toggleSlowMode alloc] init];
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
    object.seconds = metaObject->getInt32((int32_t)0x1915409f);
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
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.seconds;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x1915409f, value));
    }
}


@end
