#import "TLChatReactions.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLChatReactions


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

@implementation TLChatReactions$chatReactionsAll : TLChatReactions


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x52928bca;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xde771355;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLChatReactions$chatReactionsAll *object = [[TLChatReactions$chatReactionsAll alloc] init];
    object.flags = metaObject->getInt32((int32_t)0x81915c23);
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
}


@end

@implementation TLChatReactions$chatReactionsNone : TLChatReactions


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xeafc32bc;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xb97c27d5;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)__unused metaObject
{
    TLChatReactions$chatReactionsNone *object = [[TLChatReactions$chatReactionsNone alloc] init];
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}


@end

@implementation TLChatReactions$chatReactionsSome : TLChatReactions


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x661d4037;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x28af091f;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLChatReactions$chatReactionsSome *object = [[TLChatReactions$chatReactionsSome alloc] init];
    object.reactions = metaObject->getArray((int32_t)0xfba6d409);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.reactions;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xfba6d409, value));
    }
}


@end
