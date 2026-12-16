#import "OGPlugins.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGSDKDecorationViews : NSObject
{
    CAShapeLayer *_avatarRing;
    NSMutableArray *_gradientLayers;
    CALayer *_previousAvatarMask;
    NSDictionary *_state;
    NSMutableArray *_overlays;
    __weak UIView *_avatarTarget;
    float _baseAlpha;
    UILabel *_badge;
    UIControl *_tagControl;
    NSDictionary *_avatarShape;
    bool _baseHidden;
    NSMutableArray *_restores;
    UIView *_backdrop;
    NSMutableArray *_animatedLayers;
    UIView *_container;
    NSMutableArray *_layerRestores;
    UILabel *_signature;
    id _tagTarget;
    UIView *_nameEmoji;
    UIView *_avatarFrame;
    UIView *_nameEffect;
    UIView *_badgeImage;
}

@property (nonatomic, strong) UIView *container;
@property (nonatomic, strong) UIView *backdrop;
@property (nonatomic, strong) UILabel *badge;
@property (nonatomic, strong) UILabel *signature;
@property (nonatomic, strong) UIView *avatarFrame;
@property (nonatomic, strong) UIView *nameEmoji;
@property (nonatomic, weak) UIView *avatarTarget;
@property (nonatomic, strong) CALayer *previousAvatarMask;
@property (nonatomic, strong) CAShapeLayer *avatarRing;
@property (nonatomic, copy) NSDictionary *avatarShape;
@property (nonatomic, strong) UIView *badgeImage;
@property (nonatomic, strong) UIControl *tagControl;
@property (nonatomic, strong) id tagTarget;
@property (nonatomic, strong) UIView *nameEffect;
@property (nonatomic, strong) NSMutableArray *animatedLayers;
@property (nonatomic, strong) NSMutableArray *layerRestores;
@property (nonatomic, copy) NSDictionary *state;
@property (nonatomic) float baseAlpha;
@property (nonatomic) bool baseHidden;
@property (nonatomic, strong) NSMutableArray *restores;
@property (nonatomic, strong) NSMutableArray *overlays;
@property (nonatomic, strong) NSMutableArray *gradientLayers;

@end

#endif
