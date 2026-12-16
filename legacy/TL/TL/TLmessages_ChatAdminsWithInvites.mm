#import "TLmessages_ChatAdminsWithInvites.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLmessages_ChatAdminsWithInvites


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

@implementation TLmessages_ChatAdminsWithInvites$messages_chatAdminsWithInvites : TLmessages_ChatAdminsWithInvites


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xb69b72d7;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xd158063c;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLmessages_ChatAdminsWithInvites$messages_chatAdminsWithInvites *object = [[TLmessages_ChatAdminsWithInvites$messages_chatAdminsWithInvites alloc] init];
    object.admins = metaObject->getArray((int32_t)0x32ffdf76);
    object.users = metaObject->getArray((int32_t)0x933e5ff3);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.admins;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x32ffdf76, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.users;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x933e5ff3, value));
    }
}


@end
