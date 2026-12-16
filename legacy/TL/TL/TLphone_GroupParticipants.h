#ifndef TG_LEGACY_TL_TLPHONE_GROUPPARTICIPANTS_H
#define TG_LEGACY_TL_TLPHONE_GROUPPARTICIPANTS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLphone_GroupParticipants : NSObject <TLObject>

@property (nonatomic) int32_t count;
@property (nonatomic, retain) NSArray *participants;
@property (nonatomic, retain) NSString *next_offset;
@property (nonatomic, retain) NSArray *chats;
@property (nonatomic, retain) NSArray *users;
@property (nonatomic) int32_t version;

@end

@interface TLphone_GroupParticipants$phone_groupParticipants : TLphone_GroupParticipants


@end

#endif
