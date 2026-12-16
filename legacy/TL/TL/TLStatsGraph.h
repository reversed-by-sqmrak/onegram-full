#ifndef TG_LEGACY_TL_TLSTATSGRAPH_H
#define TG_LEGACY_TL_TLSTATSGRAPH_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLDataJSON;

@interface TLStatsGraph : NSObject <TLObject>


@end

@interface TLStatsGraph$statsGraph : TLStatsGraph

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLDataJSON *json;
@property (nonatomic, retain) NSString *zoom_token;

@end

@interface TLStatsGraph$statsGraphAsync : TLStatsGraph

@property (nonatomic, retain) NSString *token;

@end

@interface TLStatsGraph$statsGraphError : TLStatsGraph

@property (nonatomic, retain) NSString *error;

@end

#endif
