#import "TLmessages_ExportedChatInvite.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLExportedChatInvite.h"

@implementation TLmessages_ExportedChatInvite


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

@implementation TLmessages_ExportedChatInvite$messages_exportedChatInvite : TLmessages_ExportedChatInvite


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x1871be50;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x8a6364f0;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLmessages_ExportedChatInvite$messages_exportedChatInvite *object = [[TLmessages_ExportedChatInvite$messages_exportedChatInvite alloc] init];
    object.invite = metaObject->getObject((int32_t)0x97e48e45);
    object.users = metaObject->getArray((int32_t)0x933e5ff3);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.invite;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x97e48e45, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.users;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x933e5ff3, value));
    }
}


@end

@implementation TLmessages_ExportedChatInvite$messages_exportedChatInviteReplaced : TLmessages_ExportedChatInvite


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x222600ef;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x898cf280;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLmessages_ExportedChatInvite$messages_exportedChatInviteReplaced *object = [[TLmessages_ExportedChatInvite$messages_exportedChatInviteReplaced alloc] init];
    object.invite = metaObject->getObject((int32_t)0x97e48e45);
    object.n_new_invite = metaObject->getObject((int32_t)0xac192ea7);
    object.users = metaObject->getArray((int32_t)0x933e5ff3);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.invite;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x97e48e45, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.n_new_invite;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xac192ea7, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.users;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x933e5ff3, value));
    }
}


@end
