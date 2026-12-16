#import "TLRPCchannels_reportAntiSpamFalsePositive.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"

@implementation TLRPCchannels_reportAntiSpamFalsePositive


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

@implementation TLRPCchannels_reportAntiSpamFalsePositive$channels_reportAntiSpamFalsePositive : TLRPCchannels_reportAntiSpamFalsePositive


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xa850a693;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x8bc0dcb1;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCchannels_reportAntiSpamFalsePositive$channels_reportAntiSpamFalsePositive *object = [[TLRPCchannels_reportAntiSpamFalsePositive$channels_reportAntiSpamFalsePositive alloc] init];
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
    object.msg_id = metaObject->getInt32((int32_t)0xf1cc383f);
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
        value.primitive.int32Value = self.msg_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf1cc383f, value));
    }
}


@end
