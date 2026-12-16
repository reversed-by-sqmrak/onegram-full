#ifndef TG_LEGACY_TL_TLSTATSGROUPTOPINVITER_H
#define TG_LEGACY_TL_TLSTATSGROUPTOPINVITER_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLStatsGroupTopInviter : NSObject <TLObject>

@property (nonatomic) int64_t user_id;
@property (nonatomic) int32_t invitations;

@end

@interface TLStatsGroupTopInviter$statsGroupTopInviter : TLStatsGroupTopInviter


@end

#endif
