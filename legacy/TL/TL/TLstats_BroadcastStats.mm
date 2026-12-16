#import "TLstats_BroadcastStats.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLstats_BroadcastStats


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

@implementation TLstats_BroadcastStats$stats_broadcastStats : TLstats_BroadcastStats


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x396ca5fc;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xa67b2759;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLstats_BroadcastStats$stats_broadcastStats *object = [[TLstats_BroadcastStats$stats_broadcastStats alloc] init];
    object.period = metaObject->getObject((int32_t)0xc19ffb71);
    object.followers = metaObject->getObject((int32_t)0xa16436e);
    object.views_per_post = metaObject->getObject((int32_t)0x6819da1f);
    object.shares_per_post = metaObject->getObject((int32_t)0xcde745cc);
    object.reactions_per_post = metaObject->getObject((int32_t)0xaff5e7fa);
    object.views_per_story = metaObject->getObject((int32_t)0xab14c363);
    object.shares_per_story = metaObject->getObject((int32_t)0x16017f1d);
    object.reactions_per_story = metaObject->getObject((int32_t)0x2ef6d9ed);
    object.enabled_notifications = metaObject->getObject((int32_t)0x669e0506);
    object.growth_graph = metaObject->getObject((int32_t)0xc4637a36);
    object.followers_graph = metaObject->getObject((int32_t)0xc993a81f);
    object.mute_graph = metaObject->getObject((int32_t)0xfe44ae26);
    object.top_hours_graph = metaObject->getObject((int32_t)0xf8fa2f48);
    object.interactions_graph = metaObject->getObject((int32_t)0x987c52b2);
    object.iv_interactions_graph = metaObject->getObject((int32_t)0xdd7e82a1);
    object.views_by_source_graph = metaObject->getObject((int32_t)0xd93c0d95);
    object.n_new_followers_by_source_graph = metaObject->getObject((int32_t)0xf202644a);
    object.languages_graph = metaObject->getObject((int32_t)0x7997b137);
    object.reactions_by_emotion_graph = metaObject->getObject((int32_t)0x7a9d1097);
    object.story_interactions_graph = metaObject->getObject((int32_t)0xcdb13bc4);
    object.story_reactions_by_emotion_graph = metaObject->getObject((int32_t)0x10460a31);
    object.recent_posts_interactions = metaObject->getArray((int32_t)0xc4c00686);
    return object;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)values
{
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.period;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc19ffb71, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.followers;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xa16436e, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.views_per_post;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x6819da1f, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.shares_per_post;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xcde745cc, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.reactions_per_post;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xaff5e7fa, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.views_per_story;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xab14c363, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.shares_per_story;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x16017f1d, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.reactions_per_story;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2ef6d9ed, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.enabled_notifications;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x669e0506, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.growth_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc4637a36, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.followers_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc993a81f, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.mute_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xfe44ae26, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.top_hours_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf8fa2f48, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.interactions_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x987c52b2, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.iv_interactions_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xdd7e82a1, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.views_by_source_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xd93c0d95, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.n_new_followers_by_source_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xf202644a, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.languages_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7997b137, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.reactions_by_emotion_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7a9d1097, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.story_interactions_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xcdb13bc4, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.story_reactions_by_emotion_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x10460a31, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.recent_posts_interactions;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xc4c00686, value));
    }
}


@end
