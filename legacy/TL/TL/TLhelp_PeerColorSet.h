#ifndef TG_LEGACY_TL_TLHELP_PEERCOLORSET_H
#define TG_LEGACY_TL_TLHELP_PEERCOLORSET_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLhelp_PeerColorSet : NSObject <TLObject>


@end

@interface TLhelp_PeerColorSet$help_peerColorProfileSet : TLhelp_PeerColorSet

@property (nonatomic, retain) NSArray *palette_colors;
@property (nonatomic, retain) NSArray *bg_colors;
@property (nonatomic, retain) NSArray *story_colors;

@end

@interface TLhelp_PeerColorSet$help_peerColorSet : TLhelp_PeerColorSet

@property (nonatomic, retain) NSArray *colors;

@end

#endif
