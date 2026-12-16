#import "TLstats_MegagroupStats.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"


@implementation TLstats_MegagroupStats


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

@implementation TLstats_MegagroupStats$stats_megagroupStats : TLstats_MegagroupStats


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xef7ff916;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0xb9c1f654;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::tr1::shared_ptr<TLMetaObject>)metaObject
{
    TLstats_MegagroupStats$stats_megagroupStats *object = [[TLstats_MegagroupStats$stats_megagroupStats alloc] init];
    object.period = metaObject->getObject((int32_t)0xc19ffb71);
    object.members = metaObject->getObject((int32_t)0x7e4f31c2);
    object.messages = metaObject->getObject((int32_t)0x8c97b94f);
    object.viewers = metaObject->getObject((int32_t)0x6d12a8c8);
    object.posters = metaObject->getObject((int32_t)0x375dfc92);
    object.growth_graph = metaObject->getObject((int32_t)0xc4637a36);
    object.members_graph = metaObject->getObject((int32_t)0x945b3539);
    object.n_new_members_by_source_graph = metaObject->getObject((int32_t)0xb6a01739);
    object.languages_graph = metaObject->getObject((int32_t)0x7997b137);
    object.messages_graph = metaObject->getObject((int32_t)0x48677f35);
    object.actions_graph = metaObject->getObject((int32_t)0xe5676572);
    object.top_hours_graph = metaObject->getObject((int32_t)0xf8fa2f48);
    object.weekdays_graph = metaObject->getObject((int32_t)0x2b1f3c3);
    object.top_posters = metaObject->getArray((int32_t)0x841e3066);
    object.top_admins = metaObject->getArray((int32_t)0xb1b86f4d);
    object.top_inviters = metaObject->getArray((int32_t)0xbd7ba95c);
    object.users = metaObject->getArray((int32_t)0x933e5ff3);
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
        value.nativeObject = self.members;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x7e4f31c2, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.messages;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x8c97b94f, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.viewers;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x6d12a8c8, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.posters;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x375dfc92, value));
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
        value.nativeObject = self.members_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x945b3539, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.n_new_members_by_source_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb6a01739, value));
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
        value.nativeObject = self.messages_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x48677f35, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeObject;
        value.nativeObject = self.actions_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xe5676572, value));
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
        value.nativeObject = self.weekdays_graph;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x2b1f3c3, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.top_posters;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x841e3066, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.top_admins;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xb1b86f4d, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.top_inviters;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0xbd7ba95c, value));
    }
    {
        TLConstructedValue value;
        value.type = TLConstructedValueTypeVector;
        value.nativeObject = self.users;
        values->insert(std::pair<int32_t, TLConstructedValue>((int32_t)0x933e5ff3, value));
    }
}


@end
