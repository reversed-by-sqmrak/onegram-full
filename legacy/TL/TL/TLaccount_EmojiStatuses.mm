#import "TLaccount_EmojiStatuses.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLaccount_EmojiStatuses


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

@implementation TLaccount_EmojiStatuses$account_emojiStatuses : TLaccount_EmojiStatuses


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x90c467d1;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xdbd47ee5;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLaccount_EmojiStatuses$account_emojiStatuses *object = [[TLaccount_EmojiStatuses$account_emojiStatuses alloc] init];
    object.n_hash = metaObject->getInt64((int32_t)0xc152e470);
    object.statuses = metaObject->getArray((int32_t)0x43a07381);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.n_hash;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc152e470, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.statuses;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x43a07381, value));
    }
}


@end

@implementation TLaccount_EmojiStatuses$account_emojiStatusesNotModified : TLaccount_EmojiStatuses


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xd08ce645;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x3a00026b;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)__unused metaObject
{
    TLaccount_EmojiStatuses$account_emojiStatusesNotModified *object = [[TLaccount_EmojiStatuses$account_emojiStatusesNotModified alloc] init];
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}


@end
