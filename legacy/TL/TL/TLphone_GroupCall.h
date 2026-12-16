#ifndef TG_LEGACY_TL_TLPHONE_GROUPCALL_H
#define TG_LEGACY_TL_TLPHONE_GROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLGroupCall;

@interface TLphone_GroupCall : NSObject <TLObject>

@property (nonatomic, retain) TLGroupCall *call;
@property (nonatomic, retain) NSArray *participants;
@property (nonatomic, retain) NSString *participants_next_offset;
@property (nonatomic, retain) NSArray *chats;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLphone_GroupCall$phone_groupCall : TLphone_GroupCall


@end

#endif
