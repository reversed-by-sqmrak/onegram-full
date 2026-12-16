#import "TLRPCchannels_restrictSponsoredMessages.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"
#import "TLUpdates.h"

@implementation TLRPCchannels_restrictSponsoredMessages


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

@implementation TLRPCchannels_restrictSponsoredMessages$channels_restrictSponsoredMessages : TLRPCchannels_restrictSponsoredMessages


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x9ae91519;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x688e53bc;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCchannels_restrictSponsoredMessages$channels_restrictSponsoredMessages *object = [[TLRPCchannels_restrictSponsoredMessages$channels_restrictSponsoredMessages alloc] init];
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
    object.restricted = metaObject->getBool((int32_t)0xc156f10c);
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
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.restricted;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc156f10c, value));
    }
}


@end
