#import "TLEmojiStatus.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLEmojiStatus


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

@implementation TLEmojiStatus$emojiStatus : TLEmojiStatus


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xe7ff068a;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x9fbde43f;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLEmojiStatus$emojiStatus *object = [[TLEmojiStatus$emojiStatus alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.document_id = metaObject->getInt64((int32_t)0xd3da094c);
    object.until = metaObject->getInt32((int32_t)0xbf7687d7);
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
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.document_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd3da094c, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.until;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xbf7687d7, value));
    }
}


@end

@implementation TLEmojiStatus$emojiStatusCollectible : TLEmojiStatus


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x7184603b;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x8350972b;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLEmojiStatus$emojiStatusCollectible *object = [[TLEmojiStatus$emojiStatusCollectible alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.collectible_id = metaObject->getInt64((int32_t)0xc7801267);
    object.document_id = metaObject->getInt64((int32_t)0xd3da094c);
    object.title = metaObject->getString((int32_t)0xcdebf414);
    object.slug = metaObject->getString((int32_t)0x72835c9d);
    object.pattern_document_id = metaObject->getInt64((int32_t)0x4fdfaadb);
    object.center_color = metaObject->getInt32((int32_t)0xf7b88cb2);
    object.edge_color = metaObject->getInt32((int32_t)0x7f11f2e2);
    object.pattern_color = metaObject->getInt32((int32_t)0xeab3f952);
    object.text_color = metaObject->getInt32((int32_t)0x68bec839);
    object.until = metaObject->getInt32((int32_t)0xbf7687d7);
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
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.collectible_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc7801267, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.document_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd3da094c, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.title;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xcdebf414, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.slug;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x72835c9d, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.pattern_document_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x4fdfaadb, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.center_color;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf7b88cb2, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.edge_color;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7f11f2e2, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.pattern_color;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xeab3f952, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.text_color;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x68bec839, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.until;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xbf7687d7, value));
    }
}


@end

@implementation TLEmojiStatus$emojiStatusEmpty : TLEmojiStatus


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x2de11aae;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xd5d337d9;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)__unused metaObject
{
    TLEmojiStatus$emojiStatusEmpty *object = [[TLEmojiStatus$emojiStatusEmpty alloc] init];
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}


@end

@implementation TLEmojiStatus$inputEmojiStatusCollectible : TLEmojiStatus


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x7141dbf;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x65469dc3;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLEmojiStatus$inputEmojiStatusCollectible *object = [[TLEmojiStatus$inputEmojiStatusCollectible alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
    object.collectible_id = metaObject->getInt64((int32_t)0xc7801267);
    object.until = metaObject->getInt32((int32_t)0xbf7687d7);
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
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.collectible_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc7801267, value));
    }
    if (self.flags & (1 << 0))
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.until;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xbf7687d7, value));
    }
}


@end
