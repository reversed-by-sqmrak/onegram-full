#ifndef TG_LEGACY_TL_TLMESSAGES_EXPORTEDCHATINVITE_H
#define TG_LEGACY_TL_TLMESSAGES_EXPORTEDCHATINVITE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLExportedChatInvite;

@interface TLmessages_ExportedChatInvite : NSObject <TLObject>


@end

@interface TLmessages_ExportedChatInvite$messages_exportedChatInvite : TLmessages_ExportedChatInvite

@property (nonatomic, retain) TLExportedChatInvite *invite;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLmessages_ExportedChatInvite$messages_exportedChatInviteReplaced : TLmessages_ExportedChatInvite

@property (nonatomic, retain) TLExportedChatInvite *invite;
@property (nonatomic, retain) TLExportedChatInvite *n_new_invite;
@property (nonatomic, retain) NSArray *users;

@end

#endif
