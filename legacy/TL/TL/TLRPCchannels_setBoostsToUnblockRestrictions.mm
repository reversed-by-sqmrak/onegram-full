#import "TLRPCchannels_setBoostsToUnblockRestrictions.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"
#import "TLUpdates.h"

@implementation TLRPCchannels_setBoostsToUnblockRestrictions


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

@implementation TLRPCchannels_setBoostsToUnblockRestrictions$channels_setBoostsToUnblockRestrictions : TLRPCchannels_setBoostsToUnblockRestrictions


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xad399cee;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xc1cfc7f2;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCchannels_setBoostsToUnblockRestrictions$channels_setBoostsToUnblockRestrictions *object = [[TLRPCchannels_setBoostsToUnblockRestrictions$channels_setBoostsToUnblockRestrictions alloc] init];
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
    object.boosts = metaObject->getInt32((int32_t)0x6969bc92);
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
        value.primitive.int32Value = self.boosts;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x6969bc92, value));
    }
}


@end
