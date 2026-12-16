#import "TLphone_GroupCallStreamChannels.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLphone_GroupCallStreamChannels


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

@implementation TLphone_GroupCallStreamChannels$phone_groupCallStreamChannels : TLphone_GroupCallStreamChannels


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xd0e482b2;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x8a726449;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLphone_GroupCallStreamChannels$phone_groupCallStreamChannels *object = [[TLphone_GroupCallStreamChannels$phone_groupCallStreamChannels alloc] init];
    object.channels = metaObject->getArray((int32_t)0xae18efd);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.channels;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xae18efd, value));
    }
}


@end
