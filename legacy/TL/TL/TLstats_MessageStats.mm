#import "TLstats_MessageStats.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLstats_MessageStats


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

@implementation TLstats_MessageStats$stats_messageStats : TLstats_MessageStats


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x7fe91c14;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xac6ee54;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLstats_MessageStats$stats_messageStats *object = [[TLstats_MessageStats$stats_messageStats alloc] init];
    object.views_graph = metaObject->getObject((int32_t)0x7073ca2b);
    object.reactions_by_emotion_graph = metaObject->getObject((int32_t)0x7a9d1097);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.views_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7073ca2b, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.reactions_by_emotion_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7a9d1097, value));
    }
}


@end
