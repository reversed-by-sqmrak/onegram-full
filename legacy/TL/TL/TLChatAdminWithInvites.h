#ifndef TG_LEGACY_TL_TLCHATADMINWITHINVITES_H
#define TG_LEGACY_TL_TLCHATADMINWITHINVITES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLChatAdminWithInvites : NSObject <TLObject>

@property (nonatomic) int64_t admin_id;
@property (nonatomic) int32_t invites_count;
@property (nonatomic) int32_t revoked_invites_count;

@end

@interface TLChatAdminWithInvites$chatAdminWithInvites : TLChatAdminWithInvites


@end

#endif
