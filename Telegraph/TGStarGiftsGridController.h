#import "../submodules/LegacyComponents/LegacyComponents/TGViewController.h"

@class SSignal;
@class TGStarGiftCollection;
@class TGSavedStarGift;

@interface TGStarGiftsGridController : TGViewController

@property (nonatomic, copy) void (^giftsChanged)(void);
@property (nonatomic, copy) void (^selectionCompleted)(NSArray *);

- (instancetype)initWithPeerId:(int64_t)peerId canManage:(bool)canManage;
- (instancetype)initForSelectionWithPeerId:(int64_t)peerId collectionId:(int)collectionId title:(NSString *)title doneTitle:(NSString *)doneTitle;

- (void)controllerInsetUpdated:(UIEdgeInsets)inset;
- (bool)tabsVisible;
- (void)layoutTabs;
- (NSString *)titleForTab:(int)tab;
- (bool)isTabSelected:(int)tab;
- (void)rebuildTabs;
- (void)loadCollections;
- (void)selectCollectionId:(int)collectionId;
- (void)selectCollectionId:(int)collectionId force:(bool)force;
- (void)tabPressed:(id)sender;
- (void)tabLongPressed:(id)gesture;
- (void)runCollectionAction:(SSignal *)action completion:(void (^)(id))completion;
- (void)createCollection;
- (void)pickGiftsForCollection:(TGStarGiftCollection *)collection removing:(bool)removing;
- (void)presentActionsForCollection:(TGStarGiftCollection *)collection;
- (void)renameCollection:(TGStarGiftCollection *)collection;
- (void)moveCollection:(TGStarGiftCollection *)collection by:(int)offset;
- (void)deleteCollection:(TGStarGiftCollection *)collection;
- (UIImage *)selectionImage:(bool)selected;
- (void)updateSelectionIndicatorForTile:(UIView *)tile gift:(TGSavedStarGift *)gift;
- (void)toggleSelectionAtIndex:(NSUInteger)index;
- (void)selectionDonePressed;

@end
