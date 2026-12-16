#import "OGPluginProfileState.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

@interface OGPluginProfileState ()
{
    float _avatarCornerRadius;
    NSMutableArray *_surfaces;
    NSMutableArray *_surfaceClips;
    BOOL _avatarClips;
    UIView *_background;
    CATextLayer *_headerNameGlow;
    CAGradientLayer *_headerNameGradient;
    NSHashTable *_maskedSurfaces;
    UIView *_editTopBar;
    UIBarButtonItem *_presetsItem;
    BOOL _avatarRasterizes;
    NSMutableArray *_glassViews;
    UIView *_headerEditSurface;
    __weak UIScrollView *_editScroll;
    UIView *_decorationFrame;
    UIView *_headerSectionBlur;
    NSMutableArray *_hiddenViews;
    UIView *_decorationEmoji;
    UIBarButtonItem *_previousLeftButton;
    UIImage *_blurredBackground;
    BOOL _editing;
    NSDictionary *_style;
    UILabel *_emoji;
    CAShapeLayer *_editHighlight;
    UILabel *_decorationName;
    UIImage *_depthTexture;
    CAShapeLayer *_headerOutline;
    UIEdgeInsets _editOriginalInset;
    UIColor *_originalNameColor;
    NSArray *_hitBlocks;
    UIView *_header;
    CAGradientLayer *_decorationNameGradient;
    __weak TGProfileActionsCollectionItem *_actionsItem;
    NSArray *_profileRows;
    UIColor *_headerColor;
    NSUInteger _generation;
    NSSet *_hiddenSections;
    NSArray *_profileOrder;
    UIView *_cardContainer;
    UIView *_banner;
    NSMutableArray *_fieldOriginalTexts;
    NSMutableArray *_removedNativeRows;
    UIView *_avatar;
    __weak UIScrollView *_cardScroll;
    NSMutableArray *_fieldLabels;
    NSMutableArray *_installedRows;
    UIView *_avatarDimView;
    UIEdgeInsets _cardOriginalInset;
    NSMutableDictionary *_headerParts;
    __weak UIScrollView *_rowScroll;
    UIView *_avatarFrameView;
    NSArray *_cardEntries;
    NSMutableArray *_fieldOverlays;
    NSMutableArray *_removedNativeSections;
    UIView *_headerThoughtView;
    NSMutableDictionary *_cardViews;
    NSMutableSet *_headerMoved;
    NSUInteger _rowUpdateCount;
    AVAssetImageGenerator *_posterGenerator;
    NSMutableDictionary *_headerFrames;
    float _rowReserve;
    NSUInteger _cardMountLimit;
    CALayer *_avatarMask;
    NSMutableDictionary *_headerAppearance;
    UIView *_editBar;
    float _avatarAlpha;
    float _cardPrefetchScreens;
    UIBarButtonItem *_paletteItem;
    NSMutableArray *_surfaceColors;
    NSMutableDictionary *_headerTransforms;
    NSArray *_previousRightButtons;
    OGProfileActionTarget *_actionTarget;
}

@end

@implementation OGPluginProfileState

@end

#endif
