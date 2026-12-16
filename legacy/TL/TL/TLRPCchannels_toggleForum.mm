#import "TLRPCchannels_toggleForum.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"
#import "TLUpdates.h"

@implementation TLRPCchannels_toggleForum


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

@implementation TLRPCchannels_toggleForum$channels_toggleForum : TLRPCchannels_toggleForum


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xa2952b54;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x72c9a494;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLRPCchannels_toggleForum$channels_toggleForum *object = [[TLRPCchannels_toggleForum$channels_toggleForum alloc] init];
    object.channel = metaObject->getObject((int32_t)0xe11f3d41);
    object.enabled = metaObject->getBool((int32_t)0x335ec0ee);
    object.tabs = metaObject->getBool((int32_t)0xc75eac5b);
    object.sidebar = metaObject->getBool((int32_t)0xaac90392);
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
        value.primitive.boolValue = self.enabled;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x335ec0ee, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.tabs;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc75eac5b, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveBool;
        value.primitive.boolValue = self.sidebar;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xaac90392, value));
    }
}


@end
