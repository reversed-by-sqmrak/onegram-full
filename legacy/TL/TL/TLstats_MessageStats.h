#ifndef TG_LEGACY_TL_TLSTATS_MESSAGESTATS_H
#define TG_LEGACY_TL_TLSTATS_MESSAGESTATS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLStatsGraph;

@interface TLstats_MessageStats : NSObject <TLObject>

@property (nonatomic, retain) TLStatsGraph *views_graph;
@property (nonatomic, retain) TLStatsGraph *reactions_by_emotion_graph;

@end

@interface TLstats_MessageStats$stats_messageStats : TLstats_MessageStats


@end

#endif
