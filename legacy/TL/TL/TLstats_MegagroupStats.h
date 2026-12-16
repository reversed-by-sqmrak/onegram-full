#ifndef TG_LEGACY_TL_TLSTATS_MEGAGROUPSTATS_H
#define TG_LEGACY_TL_TLSTATS_MEGAGROUPSTATS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLStatsAbsValueAndPrev;
@class TLStatsDateRangeDays;
@class TLStatsGraph;

@interface TLstats_MegagroupStats : NSObject <TLObject>

@property (nonatomic, retain) TLStatsDateRangeDays *period;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *members;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *messages;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *viewers;
@property (nonatomic, retain) TLStatsAbsValueAndPrev *posters;
@property (nonatomic, retain) TLStatsGraph *growth_graph;
@property (nonatomic, retain) TLStatsGraph *members_graph;
@property (nonatomic, retain) TLStatsGraph *n_new_members_by_source_graph;
@property (nonatomic, retain) TLStatsGraph *languages_graph;
@property (nonatomic, retain) TLStatsGraph *messages_graph;
@property (nonatomic, retain) TLStatsGraph *actions_graph;
@property (nonatomic, retain) TLStatsGraph *top_hours_graph;
@property (nonatomic, retain) TLStatsGraph *weekdays_graph;
@property (nonatomic, retain) NSArray *top_posters;
@property (nonatomic, retain) NSArray *top_admins;
@property (nonatomic, retain) NSArray *top_inviters;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLstats_MegagroupStats$stats_megagroupStats : TLstats_MegagroupStats


@end

#endif
