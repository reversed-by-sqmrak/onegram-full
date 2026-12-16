#ifndef TG_LEGACY_TL_TLCHATFULL_H
#define TG_LEGACY_TL_TLCHATFULL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLChatParticipants;
@class TLPhoto;
@class TLPeerNotifySettings;
@class TLExportedChatInvite;
@class TLChatReactions;

@interface TLChatFull : NSObject <TLObject>

@property (nonatomic) int64_t n_id;
@property (nonatomic, retain) TLChatParticipants *participants;
@property (nonatomic, retain) TLPhoto *chat_photo;
@property (nonatomic, retain) TLPeerNotifySettings *notify_settings;
@property (nonatomic, retain) TLExportedChatInvite *exported_invite;
@property (nonatomic, retain) NSArray *bot_info;

@end

@interface TLChatFull$chatFull : TLChatFull

@property (nonatomic) int32_t flags;
@property (nonatomic) int32_t ttl_period;
@property (nonatomic) int32_t requests_pending;
@property (nonatomic, retain) NSArray *recent_requesters;
@property (nonatomic, retain) TLChatReactions *available_reactions;
@property (nonatomic) int32_t reactions_limit;

@end

#endif
