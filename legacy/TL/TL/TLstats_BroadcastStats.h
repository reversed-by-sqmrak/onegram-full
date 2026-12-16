#ifndef TG_LEGACY_TL_TLSTATS_BROADCASTSTATS_H
#define TG_LEGACY_TL_TLSTATS_BROADCASTSTATS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLStatsAbsValueAndPrev;
@class TLStatsDateRangeDays;
@class TLStatsGraph;
@class TLStatsPercentValue;

@interface TLstats_BroadcastStats : NSObject <TLObject>

@property (nonatomic, retain) TLStatsDateRangeDays *period;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *followers;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *views_per_post;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *shares_per_post;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *reactions_per_post;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *views_per_story;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *shares_per_story;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *reactions_per_story;
@property (nonatomic, retain) TLStatsPercentValue *enabled_notifications;
@property (nonatomic, retain) TLStatsGraph *growth_graph;
@property (nonatomic, retain) TLStatsGraph *followers_graph;
@property (nonatomic, retain) TLStatsGraph *mute_graph;
@property (nonatomic, retain) TLStatsGraph *top_hours_graph;
@property (nonatomic, retain) TLStatsGraph *interactions_graph;
@property (nonatomic, retain) TLStatsGraph *iv_interactions_graph;
@property (nonatomic, retain) TLStatsGraph *views_by_source_graph;
@property (nonatomic, retain) TLStatsGraph *n_new_followers_by_source_graph;
@property (nonatomic, retain) TLStatsGraph *languages_graph;
@property (nonatomic, retain) TLStatsGraph *reactions_by_emotion_graph;
@property (nonatomic, retain) TLStatsGraph *story_interactions_graph;
@property (nonatomic, retain) TLStatsGraph *story_reactions_by_emotion_graph;
@property (nonatomic, retain) NSArray *recent_posts_interactions;

@end

@interface TLstats_BroadcastStats$stats_broadcastStats : TLstats_BroadcastStats


@end

#endif
