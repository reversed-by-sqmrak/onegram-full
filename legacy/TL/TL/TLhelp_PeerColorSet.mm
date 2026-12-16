#import "TLhelp_PeerColorSet.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLhelp_PeerColorSet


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

@implementation TLhelp_PeerColorSet$help_peerColorProfileSet : TLhelp_PeerColorSet


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x767d61eb;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x3c598913;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLhelp_PeerColorSet$help_peerColorProfileSet *object = [[TLhelp_PeerColorSet$help_peerColorProfileSet alloc] init];
    object.palette_colors = metaObject->getArray((int32_t)0xc7dd7d4d);
    object.bg_colors = metaObject->getArray((int32_t)0x407bd5c2);
    object.story_colors = metaObject->getArray((int32_t)0x47611bc7);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.palette_colors;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc7dd7d4d, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.bg_colors;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x407bd5c2, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.story_colors;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x47611bc7, value));
    }
}


@end

@implementation TLhelp_PeerColorSet$help_peerColorSet : TLhelp_PeerColorSet


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x26219a58;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xb7e04bd0;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLhelp_PeerColorSet$help_peerColorSet *object = [[TLhelp_PeerColorSet$help_peerColorSet alloc] init];
    object.colors = metaObject->getArray((int32_t)0x9b93eb30);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.colors;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9b93eb30, value));
    }
}


@end
