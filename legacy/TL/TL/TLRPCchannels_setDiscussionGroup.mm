#import "TLRPCchannels_setDiscussionGroup.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"

@implementation TLRPCchannels_setDiscussionGroup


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

@implementation TLRPCchannels_setDiscussionGroup$channels_setDiscussionGroup : TLRPCchannels_setDiscussionGroup


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x40582bb2;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x9b5080dd;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCchannels_setDiscussionGroup$channels_setDiscussionGroup *object = [[TLRPCchannels_setDiscussionGroup$channels_setDiscussionGroup alloc] init];
    object.broadcast = metaObject->getObject((int32_t)0x325b36b);
    object.group = metaObject->getObject((int32_t)0x5a6e0b4);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.broadcast;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x325b36b, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.group;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x5a6e0b4, value));
    }
}


@end
