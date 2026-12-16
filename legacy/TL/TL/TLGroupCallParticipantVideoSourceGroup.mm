#import "TLGroupCallParticipantVideoSourceGroup.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLGroupCallParticipantVideoSourceGroup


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

@implementation TLGroupCallParticipantVideoSourceGroup$groupCallParticipantVideoSourceGroup : TLGroupCallParticipantVideoSourceGroup


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xdcb118b7;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xf4c6eb6;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLGroupCallParticipantVideoSourceGroup$groupCallParticipantVideoSourceGroup *object = [[TLGroupCallParticipantVideoSourceGroup$groupCallParticipantVideoSourceGroup alloc] init];
    object.semantics = metaObject->getString((int32_t)0xc3b04274);
    object.sources = metaObject->getArray((int32_t)0x7392958);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.semantics;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc3b04274, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.sources;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7392958, value));
    }
}


@end
