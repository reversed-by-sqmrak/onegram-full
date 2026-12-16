#ifndef TG_LEGACY_TL_TLMESSAGES_CHATINVITEIMPORTERS_H
#define TG_LEGACY_TL_TLMESSAGES_CHATINVITEIMPORTERS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLmessages_ChatInviteImporters : NSObject <TLObject>

@property (nonatomic) int32_t count;
@property (nonatomic, retain) NSArray *importers;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLmessages_ChatInviteImporters$messages_chatInviteImporters : TLmessages_ChatInviteImporters


@end

#endif
