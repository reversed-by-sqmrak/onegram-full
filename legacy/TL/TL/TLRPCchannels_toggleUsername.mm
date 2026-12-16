#import "TLRPCchannels_toggleUsername.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"

@implementation TLRPCchannels_toggleUsername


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

@implementation TLRPCchannels_toggleUsername$channels_toggleUsername : TLRPCchannels_toggleUsername


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x50f24105;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xc30c5651;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCchannels_toggleUsername$channels_toggleUsername *object = [[TLRPCchannels_toggleUsername$channels_toggleUsername alloc] init];
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
    object.username = metaObject->getString((int32_t)0x626830ca);
    object.active = metaObject->getBool((int32_t)0xd9f9d768);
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
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.username;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x626830ca, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.active;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd9f9d768, value));
    }
}


@end
