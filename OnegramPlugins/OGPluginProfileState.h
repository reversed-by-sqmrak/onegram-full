#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>

@class OGProfileActionTarget;
@class TGProfileActionsCollectionItem;

@interface OGPluginProfileState : NSObject

@property (nonatomic, strong) UIView *banner;
@property (nonatomic, strong) UIView *background;
@property (nonatomic, strong) UIView *avatar;
@property (nonatomic, strong) UIView *avatarDimView;
@property (nonatomic, strong) UIView *avatarFrameView;
@property (nonatomic, strong) UIView *headerThoughtView;
@property (nonatomic, strong) AVAssetImageGenerator *posterGenerator;
@property (nonatomic, strong) CALayer *avatarMask;
@property (nonatomic, assign) float avatarAlpha;
@property (nonatomic, assign) float avatarCornerRadius;
@property (nonatomic, assign) BOOL avatarClips;
@property (nonatomic, assign) BOOL avatarRasterizes;
@property (nonatomic, strong) UILabel *emoji;
@property (nonatomic, strong) UIView *decorationFrame;
@property (nonatomic, strong) UIView *decorationEmoji;
@property (nonatomic, strong) UILabel *decorationName;
@property (nonatomic, strong) UIColor *originalNameColor;
@property (nonatomic, strong) CAGradientLayer *decorationNameGradient;
@property (nonatomic, strong) UIView *header;
@property (nonatomic, strong) UIColor *headerColor;
@property (nonatomic, strong) UIView *cardContainer;
@property (nonatomic, weak) UIScrollView *cardScroll;
@property (nonatomic, assign) UIEdgeInsets cardOriginalInset;
@property (nonatomic, strong) NSArray *cardEntries;
@property (nonatomic, strong) NSMutableDictionary *cardViews;
@property (nonatomic, assign) NSUInteger cardMountLimit;
@property (nonatomic, assign) float cardPrefetchScreens;
@property (nonatomic, strong) NSMutableArray *surfaces;
@property (nonatomic, strong) NSMutableArray *surfaceColors;
@property (nonatomic, strong) NSMutableArray *surfaceClips;
@property (nonatomic, strong) NSHashTable *maskedSurfaces;
@property (nonatomic, strong) NSMutableArray *glassViews;
@property (nonatomic, strong) NSMutableArray *hiddenViews;
@property (nonatomic, strong) NSDictionary *style;
@property (nonatomic, assign) NSUInteger generation;
@property (nonatomic, strong) UIImage *blurredBackground;
@property (nonatomic, strong) UIImage *depthTexture;
@property (nonatomic, strong) NSArray *hitBlocks;
@property (nonatomic, strong) OGProfileActionTarget *actionTarget;
@property (nonatomic, weak) TGProfileActionsCollectionItem *actionsItem;
@property (nonatomic, strong) NSMutableArray *fieldLabels;
@property (nonatomic, strong) NSMutableArray *fieldOriginalTexts;
@property (nonatomic, strong) NSMutableArray *fieldOverlays;
@property (nonatomic, strong) NSMutableDictionary *headerParts;
@property (nonatomic, strong) NSMutableDictionary *headerFrames;
@property (nonatomic, strong) NSMutableSet *headerMoved;
@property (nonatomic, strong) NSMutableDictionary *headerTransforms;
@property (nonatomic, strong) NSMutableDictionary *headerAppearance;
@property (nonatomic, strong) CAGradientLayer *headerNameGradient;
@property (nonatomic, strong) CATextLayer *headerNameGlow;
@property (nonatomic, strong) UIView *headerSectionBlur;
@property (nonatomic, strong) UIView *headerEditSurface;
@property (nonatomic, strong) CAShapeLayer *headerOutline;
@property (nonatomic, strong) CAShapeLayer *editHighlight;
@property (nonatomic, assign) BOOL editing;
@property (nonatomic, strong) NSArray *profileRows;
@property (nonatomic, strong) NSArray *profileOrder;
@property (nonatomic, strong) NSSet *hiddenSections;
@property (nonatomic, strong) NSMutableArray *installedRows;
@property (nonatomic, strong) NSMutableArray *removedNativeRows;
@property (nonatomic, strong) NSMutableArray *removedNativeSections;
@property (nonatomic, weak) UIScrollView *rowScroll;
@property (nonatomic, assign) float rowReserve;
@property (nonatomic, assign) NSUInteger rowUpdateCount;
@property (nonatomic, strong) NSArray *previousRightButtons;
@property (nonatomic, strong) UIBarButtonItem *paletteItem;
@property (nonatomic, strong) UIView *editBar;
@property (nonatomic, strong) UIView *editTopBar;
@property (nonatomic, strong) UIBarButtonItem *presetsItem;
@property (nonatomic, strong) UIBarButtonItem *previousLeftButton;
@property (nonatomic, weak) UIScrollView *editScroll;
@property (nonatomic, assign) UIEdgeInsets editOriginalInset;

@end

#endif
