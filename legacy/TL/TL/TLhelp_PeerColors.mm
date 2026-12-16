#import "TLhelp_PeerColors.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLhelp_PeerColors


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

@implementation TLhelp_PeerColors$help_peerColors : TLhelp_PeerColors


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xf8ed08;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xd0faf165;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLhelp_PeerColors$help_peerColors *object = [[TLhelp_PeerColors$help_peerColors alloc] init];
    object.n_hash = metaObject->getInt32((int32_t)0xc152e470);
    object.colors = metaObject->getArray((int32_t)0x9b93eb30);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.n_hash;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc152e470, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.colors;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9b93eb30, value));
    }
}


@end

@implementation TLhelp_PeerColors$help_peerColorsNotModified : TLhelp_PeerColors


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x2ba1f5ce;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x4e4d3f3b;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)__unused metaObject
{
    TLhelp_PeerColors$help_peerColorsNotModified *object = [[TLhelp_PeerColors$help_peerColorsNotModified alloc] init];
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}


@end
