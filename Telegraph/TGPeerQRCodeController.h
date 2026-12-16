#import "../submodules/LegacyComponents/LegacyComponents/TGViewController.h"

@class TGUser;
@class TGConversation;

@interface TGPeerQRCodeController : TGViewController

+ (UIImage *)navigationIconWithColor:(UIColor *)color;

- (instancetype)initWithUser:(TGUser *)user;
- (instancetype)initWithConversation:(TGConversation *)conversation;
- (void)commonInit;
- (void)dealloc;
- (UIColor *)themeColorAtIndex:(unsigned int)index component:(unsigned int)component;
- (void)loadView;
- (void)loadAvatar;
- (UIImage *)themeSwatchImageAtIndex:(unsigned int)index selected:(bool)selected;
- (void)applyTheme:(bool)animated;
- (void)renderCode;
- (void)themeButtonPressed:(UIButton *)button;
- (void)controllerInsetUpdated:(UIEdgeInsets)previousInset;
- (void)viewWillLayoutSubviews;
- (void)layoutContent;
- (void)requestContactLink;
- (void)updateExpiry;
- (void)linkExpired;
- (UIImage *)shareImage;
- (void)sharePressed;

@end
