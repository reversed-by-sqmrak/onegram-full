#import "TLChatAdminWithInvites.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLChatAdminWithInvites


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

@implementation TLChatAdminWithInvites$chatAdminWithInvites : TLChatAdminWithInvites


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xf2ecef23;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x9b54a070;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLChatAdminWithInvites$chatAdminWithInvites *object = [[TLChatAdminWithInvites$chatAdminWithInvites alloc] init];
    object.admin_id = metaObject->getInt64((int32_t)0xdf3d1ee7);
    object.invites_count = metaObject->getInt32((int32_t)0x53fb298c);
    object.revoked_invites_count = metaObject->getInt32((int32_t)0x999d1b41);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt64;
        value.primitive.int64Value = self.admin_id;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xdf3d1ee7, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.invites_count;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x53fb298c, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypePrimitiveInt32;
        value.primitive.int32Value = self.revoked_invites_count;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x999d1b41, value));
    }
}


@end
