#ifndef TG_LEGACY_TL_TLINPUTWALLPAPER_H
#define TG_LEGACY_TL_TLINPUTWALLPAPER_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLInputWallPaper : NSObject <TLObject>


@end

@interface TLInputWallPaper$inputWallPaper : TLInputWallPaper

@property (nonatomic) int64_t n_id;
@property (nonatomic) int64_t access_hash;

@end

@interface TLInputWallPaper$inputWallPaperNoFile : TLInputWallPaper

@property (nonatomic) int64_t n_id;

@end

@interface TLInputWallPaper$inputWallPaperSlug : TLInputWallPaper

@property (nonatomic, retain) NSString *slug;

@end

#endif
