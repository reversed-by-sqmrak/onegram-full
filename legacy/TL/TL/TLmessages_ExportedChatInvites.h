#ifndef TG_LEGACY_TL_TLMESSAGES_EXPORTEDCHATINVITES_H
#define TG_LEGACY_TL_TLMESSAGES_EXPORTEDCHATINVITES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLmessages_ExportedChatInvites : NSObject <TLObject>

@property (nonatomic) int32_t count;
@property (nonatomic, retain) NSArray *invites;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLmessages_ExportedChatInvites$messages_exportedChatInvites : TLmessages_ExportedChatInvites


@end

#endif
