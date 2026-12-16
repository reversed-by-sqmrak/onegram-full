#ifndef TG_LEGACY_TL_TLRPCHELP_GETPEERCOLORS_H
#define TG_LEGACY_TL_TLRPCHELP_GETPEERCOLORS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLhelp_PeerColors;

@interface TLRPChelp_getPeerColors : TLMetaRpc

@property (nonatomic) int32_t n_hash;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPChelp_getPeerColors$help_getPeerColors : TLRPChelp_getPeerColors


@end

#endif
