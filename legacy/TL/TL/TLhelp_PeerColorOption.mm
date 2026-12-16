#import "TLhelp_PeerColorOption.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLhelp_PeerColorOption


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

@implementation TLhelp_PeerColorOption$help_peerColorOption : TLhelp_PeerColorOption


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xadec6ebe;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x871fc1f3;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLhelp_PeerColorOption$help_peerColorOption *object = [[TLhelp_PeerColorOption$help_peerColorOption alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.color_id = metaObject->getInt32((int32_t)0x407a37b4);
    object.colors = metaObject->getObject((int32_t)0x9b93eb30);
    object.dark_colors = metaObject->getObject((int32_t)0x559ca183);
    object.channel_min_level = metaObject->getInt32((int32_t)0x880dbe28);
    object.group_min_level = metaObject->getInt32((int32_t)0x7ecfd269);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.flags;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x81915c23, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.color_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x407a37b4, value));
    }
    if (self.flags & (1 << 1))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.colors;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9b93eb30, value));
    }
    if (self.flags & (1 << 2))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.dark_colors;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x559ca183, value));
    }
    if (self.flags & (1 << 3))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.channel_min_level;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x880dbe28, value));
    }
    if (self.flags & (1 << 4))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.group_min_level;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7ecfd269, value));
    }
}


@end
