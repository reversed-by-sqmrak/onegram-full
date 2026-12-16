#import "TLInputGroupCall.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLInputGroupCall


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

@implementation TLInputGroupCall$inputGroupCall : TLInputGroupCall


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xd8aa840f;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x9d9de9bc;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLInputGroupCall$inputGroupCall *object = [[TLInputGroupCall$inputGroupCall alloc] init];
    object.n_id = metaObject->getInt64((int32_t)0x7a5601fb);
    object.access_hash = metaObject->getInt64((int32_t)0x8f305224);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.n_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7a5601fb, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.access_hash;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x8f305224, value));
    }
}


@end

@implementation TLInputGroupCall$inputGroupCallInviteMessage : TLInputGroupCall


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x8c10603f;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xb8c8c8e4;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLInputGroupCall$inputGroupCallInviteMessage *object = [[TLInputGroupCall$inputGroupCallInviteMessage alloc] init];
    object.msg_id = metaObject->getInt32((int32_t)0xf1cc383f);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.msg_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf1cc383f, value));
    }
}


@end

@implementation TLInputGroupCall$inputGroupCallSlug : TLInputGroupCall


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xfe06823f;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x73ac40e0;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLInputGroupCall$inputGroupCallSlug *object = [[TLInputGroupCall$inputGroupCallSlug alloc] init];
    object.slug = metaObject->getString((int32_t)0x72835c9d);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.slug;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x72835c9d, value));
    }
}


@end
