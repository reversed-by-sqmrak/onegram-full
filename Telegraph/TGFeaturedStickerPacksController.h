#import "TGCollectionMenuController.h"

@interface TGFeaturedStickerPacksController : TGCollectionMenuController

- (instancetype)initWithMasksMode:(bool)masksMode;
- (void)applyFeaturedPacks:(NSArray *)packs installedPackIds:(NSSet *)installedPackIds;

@end
