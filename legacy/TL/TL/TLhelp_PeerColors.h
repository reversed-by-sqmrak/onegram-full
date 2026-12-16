#ifndef TG_LEGACY_TL_TLHELP_PEERCOLORS_H
#define TG_LEGACY_TL_TLHELP_PEERCOLORS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLhelp_PeerColors : NSObject <TLObject>


@end

@interface TLhelp_PeerColors$help_peerColors : TLhelp_PeerColors

@property (nonatomic) int32_t n_hash;
@property (nonatomic, retain) NSArray *colors;

@end

@interface TLhelp_PeerColors$help_peerColorsNotModified : TLhelp_PeerColors


@end

#endif
