#ifndef TG_LEGACY_TL_TLMESSAGES_CHATADMINSWITHINVITES_H
#define TG_LEGACY_TL_TLMESSAGES_CHATADMINSWITHINVITES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLmessages_ChatAdminsWithInvites : NSObject <TLObject>

@property (nonatomic, retain) NSArray *admins;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLmessages_ChatAdminsWithInvites$messages_chatAdminsWithInvites : TLmessages_ChatAdminsWithInvites


@end

#endif
