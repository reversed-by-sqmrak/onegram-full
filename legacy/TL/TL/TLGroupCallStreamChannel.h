#ifndef TG_LEGACY_TL_TLGROUPCALLSTREAMCHANNEL_H
#define TG_LEGACY_TL_TLGROUPCALLSTREAMCHANNEL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLGroupCallStreamChannel : NSObject <TLObject>

@property (nonatomic) int32_t channel;
@property (nonatomic) int32_t scale;
@property (nonatomic) int64_t last_timestamp_ms;

@end

@interface TLGroupCallStreamChannel$groupCallStreamChannel : TLGroupCallStreamChannel


@end

#endif
