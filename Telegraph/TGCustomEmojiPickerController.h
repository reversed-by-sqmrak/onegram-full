#import "../submodules/LegacyComponents/LegacyComponents/TGViewController.h"

@class SSignal;

@interface TGCustomEmojiPickerController : TGViewController

@property (nonatomic, copy) void (^completion)(int64_t documentId);

- (instancetype)initWithTitle:(NSString *)title removeTitle:(NSString *)removeTitle featuredTitle:(NSString *)featuredTitle featuredDocumentIds:(SSignal *)featuredDocumentIds;
- (void)dealloc;
- (void)loadView;
- (void)_loadFeatured:(NSArray *)documentIds;
- (void)controllerInsetUpdated:(UIEdgeInsets)previousInset;
- (void)removePressed;
- (void)_complete:(int64_t)documentId;

@end
