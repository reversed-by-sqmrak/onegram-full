#ifndef TG_LEGACY_TL_TLCHATINVITEIMPORTER_H
#define TG_LEGACY_TL_TLCHATINVITEIMPORTER_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLChatInviteImporter : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) int64_t user_id;
@property (nonatomic) int32_t date;
@property (nonatomic, retain) NSString *about;
@property (nonatomic) int64_t approved_by;

@end

@interface TLChatInviteImporter$chatInviteImporter : TLChatInviteImporter


@end

#endif
