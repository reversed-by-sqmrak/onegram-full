#import "TLRPCchannels_getGroupsForDiscussion.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLmessages_Chats.h"

@implementation TLRPCchannels_getGroupsForDiscussion


- (Class)responseClass
{
    return [TLmessages_Chats class];
}

- (int)impliedResponseSignature
{
    return 0;
}

- (int)layerVersion
{
    return 233;
}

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

@implementation TLRPCchannels_getGroupsForDiscussion$channels_getGroupsForDiscussion : TLRPCchannels_getGroupsForDiscussion


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xf5dad378;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xb1fb7078;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)__unused metaObject
{
    TLRPCchannels_getGroupsForDiscussion$channels_getGroupsForDiscussion *object = [[TLRPCchannels_getGroupsForDiscussion$channels_getGroupsForDiscussion alloc] init];
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}


@end
