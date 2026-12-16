#import "TLphone_ExportedGroupCallInvite.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLphone_ExportedGroupCallInvite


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

@implementation TLphone_ExportedGroupCallInvite$phone_exportedGroupCallInvite : TLphone_ExportedGroupCallInvite


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x204bd158;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x38e74c65;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLphone_ExportedGroupCallInvite$phone_exportedGroupCallInvite *object = [[TLphone_ExportedGroupCallInvite$phone_exportedGroupCallInvite alloc] init];
    object.link = metaObject->getString((int32_t)0xc58224f9);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeString;
        value.nativeObject = self.link;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc58224f9, value));
    }
}


@end
