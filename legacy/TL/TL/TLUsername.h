#ifndef TG_LEGACY_TL_TLUSERNAME_H
#define TG_LEGACY_TL_TLUSERNAME_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLUsername : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) NSString *username;

@end

@interface TLUsername$username : TLUsername


@end

#endif
