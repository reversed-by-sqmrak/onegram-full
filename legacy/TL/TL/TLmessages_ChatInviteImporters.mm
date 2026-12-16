#import "TLmessages_ChatInviteImporters.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLmessages_ChatInviteImporters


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

@implementation TLmessages_ChatInviteImporters$messages_chatInviteImporters : TLmessages_ChatInviteImporters


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x81b6b00a;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x20c5128d;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLmessages_ChatInviteImporters$messages_chatInviteImporters *object = [[TLmessages_ChatInviteImporters$messages_chatInviteImporters alloc] init];
    object.count = metaObject->getInt32((int32_t)0x5fa6aa74);
    object.importers = metaObject->getArray((int32_t)0x840bbc0a);
    object.users = metaObject->getArray((int32_t)0x933e5ff3);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.count;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x5fa6aa74, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.importers;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x840bbc0a, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.users;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x933e5ff3, value));
    }
}


@end
