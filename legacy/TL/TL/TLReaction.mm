#import "TLReaction.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLReaction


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

@implementation TLReaction$reactionCustomEmoji : TLReaction


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x8935fc73;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xcad8dcf8;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLReaction$reactionCustomEmoji *object = [[TLReaction$reactionCustomEmoji alloc] init];
    object.document_id = metaObject->getInt64((int32_t)0xd3da094c);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.document_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd3da094c, value));
    }
}


@end

@implementation TLReaction$reactionEmoji : TLReaction


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x1b2286b8;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x984d7bf6;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLReaction$reactionEmoji *object = [[TLReaction$reactionEmoji alloc] init];
    object.emoticon = metaObject->getString((int32_t)0x9458ad3a);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.emoticon;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x9458ad3a, value));
    }
}


@end

@implementation TLReaction$reactionEmpty : TLReaction


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x79f5d419;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x3a9f6053;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)__unused metaObject
{
    TLReaction$reactionEmpty *object = [[TLReaction$reactionEmpty alloc] init];
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}


@end

@implementation TLReaction$reactionPaid : TLReaction


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x523da4eb;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x89a9cb47;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)__unused metaObject
{
    TLReaction$reactionPaid *object = [[TLReaction$reactionPaid alloc] init];
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}


@end
