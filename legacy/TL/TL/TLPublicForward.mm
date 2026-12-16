#import "TLPublicForward.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLMessage.h"
#import "TLPeer.h"

@implementation TLPublicForward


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

@implementation TLPublicForward$publicForwardMessage : TLPublicForward


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x1f2bf4a;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x2a0469b9;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLPublicForward$publicForwardMessage *object = [[TLPublicForward$publicForwardMessage alloc] init];
    object.message = metaObject->getObject((int32_t)0xc43b7853);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.message;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc43b7853, value));
    }
}


@end

@implementation TLPublicForward$publicForwardStory : TLPublicForward


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xedf3add0;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x2bd32377;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLPublicForward$publicForwardStory *object = [[TLPublicForward$publicForwardStory alloc] init];
    object.peer = metaObject->getObject((int32_t)0x9344c37d);
    object.story = metaObject->getObject((int32_t)0xd00cf6f4);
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
        value.nativeObject = self.story;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd00cf6f4, value));
    }
}


@end
