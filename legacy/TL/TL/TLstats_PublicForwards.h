#ifndef TG_LEGACY_TL_TLSTATS_PUBLICFORWARDS_H
#define TG_LEGACY_TL_TLSTATS_PUBLICFORWARDS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLstats_PublicForwards : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) int32_t count;
@property (nonatomic, retain) NSArray *forwards;
@property (nonatomic, retain) NSString *next_offset;
@property (nonatomic, retain) NSArray *chats;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLstats_PublicForwards$stats_publicForwards : TLstats_PublicForwards


@end

#endif
