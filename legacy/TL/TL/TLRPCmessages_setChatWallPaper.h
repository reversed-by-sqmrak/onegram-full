#ifndef TG_LEGACY_TL_TLRPCMESSAGES_SETCHATWALLPAPER_H
#define TG_LEGACY_TL_TLRPCMESSAGES_SETCHATWALLPAPER_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;
@class TLInputWallPaper;
@class TLUpdates;
@class TLWallPaperSettings;

@interface TLRPCmessages_setChatWallPaper : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) TLInputWallPaper *wallpaper;
@property (nonatomic, retain) TLWallPaperSettings *settings;
@property (nonatomic) int32_t n_id;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

@interface TLRPCmessages_setChatWallPaper$messages_setChatWallPaper : TLRPCmessages_setChatWallPaper


@end

#endif
