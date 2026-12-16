#ifndef TG_LEGACY_TL_TLHELP_PEERCOLOROPTION_H
#define TG_LEGACY_TL_TLHELP_PEERCOLOROPTION_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLhelp_PeerColorSet;

@interface TLhelp_PeerColorOption : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) int32_t color_id;
@property (nonatomic, retain) TLhelp_PeerColorSet *colors;
@property (nonatomic, retain) TLhelp_PeerColorSet *dark_colors;
@property (nonatomic) int32_t channel_min_level;
@property (nonatomic) int32_t group_min_level;

@end

@interface TLhelp_PeerColorOption$help_peerColorOption : TLhelp_PeerColorOption


@end

#endif
