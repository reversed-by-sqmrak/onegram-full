#ifndef TG_LEGACY_TL_TLINPUTGROUPCALL_H
#define TG_LEGACY_TL_TLINPUTGROUPCALL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLInputGroupCall : NSObject <TLObject>


@end

@interface TLInputGroupCall$inputGroupCall : TLInputGroupCall

@property (nonatomic) int64_t n_id;
@property (nonatomic) int64_t access_hash;

@end

@interface TLInputGroupCall$inputGroupCallInviteMessage : TLInputGroupCall

@property (nonatomic) int32_t msg_id;

@end

@interface TLInputGroupCall$inputGroupCallSlug : TLInputGroupCall

@property (nonatomic, retain) NSString *slug;

@end

#endif
