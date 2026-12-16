#ifndef TG_LEGACY_TL_TLRPCPHONE_EDITGROUPCALLTITLE_H
#define TG_LEGACY_TL_TLRPCPHONE_EDITGROUPCALLTITLE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputGroupCall;
@class TLUpdates;

@interface TLRPCphone_editGroupCallTitle : TLMetaRpc

@property (nonatomic, retain) TLInputGroupCall *call;
@property (nonatomic, retain) NSString *title;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCphone_editGroupCallTitle$phone_editGroupCallTitle : TLRPCphone_editGroupCallTitle


@end

#endif
