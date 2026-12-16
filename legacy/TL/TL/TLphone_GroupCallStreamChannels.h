#ifndef TG_LEGACY_TL_TLPHONE_GROUPCALLSTREAMCHANNELS_H
#define TG_LEGACY_TL_TLPHONE_GROUPCALLSTREAMCHANNELS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLphone_GroupCallStreamChannels : NSObject <TLObject>

@property (nonatomic, retain) NSArray *channels;

@end

@interface TLphone_GroupCallStreamChannels$phone_groupCallStreamChannels : TLphone_GroupCallStreamChannels


@end

#endif
