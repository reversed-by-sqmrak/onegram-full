#ifndef TG_LEGACY_TL_TLPHONE_EXPORTEDGROUPCALLINVITE_H
#define TG_LEGACY_TL_TLPHONE_EXPORTEDGROUPCALLINVITE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLphone_ExportedGroupCallInvite : NSObject <TLObject>

@property (nonatomic, retain) NSString *link;

@end

@interface TLphone_ExportedGroupCallInvite$phone_exportedGroupCallInvite : TLphone_ExportedGroupCallInvite


@end

#endif
