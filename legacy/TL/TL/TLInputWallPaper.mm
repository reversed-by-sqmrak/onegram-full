#import "TLInputWallPaper.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLInputWallPaper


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

@implementation TLInputWallPaper$inputWallPaper : TLInputWallPaper


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xe630b979;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x4280c0f3;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLInputWallPaper$inputWallPaper *object = [[TLInputWallPaper$inputWallPaper alloc] init];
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

@implementation TLInputWallPaper$inputWallPaperNoFile : TLInputWallPaper


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x967a462e;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xc4883d02;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLInputWallPaper$inputWallPaperNoFile *object = [[TLInputWallPaper$inputWallPaperNoFile alloc] init];
    object.n_id = metaObject->getInt64((int32_t)0x7a5601fb);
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
}


@end

@implementation TLInputWallPaper$inputWallPaperSlug : TLInputWallPaper


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x72091c80;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xbf8a269e;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLInputWallPaper$inputWallPaperSlug *object = [[TLInputWallPaper$inputWallPaperSlug alloc] init];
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
