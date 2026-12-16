#import "OGPlugins.h"
#import <UIKit/UIKit.h>

#if OG_PLUGINS_AVAILABLE

#import "../Telegraph/TGCollectionItemView.h"

@class OGProfileRowItem;
@class OGPluginSceneView;
@class TGPresentation;

@interface OGProfileRowView : TGCollectionItemView

@property (nonatomic, strong) OGPluginSceneView *scene;
@property (nonatomic, strong) NSMutableArray *scenePlanes;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *detailLabel;
@property (nonatomic, weak) OGProfileRowItem *profileItem;
@property (nonatomic) CGPoint dragStart;
@property (nonatomic) BOOL rowDragging;
@property (nonatomic) BOOL rowResizing;

- (instancetype)initWithFrame:(CGRect)frame;
- (void)renderRow:(OGProfileRowItem *)rowItem;
- (void)setPresentation:(TGPresentation *)presentation;
- (void)layoutSubviews;
- (void)sendGesture:(NSString *)gesture;
- (void)tapped:(UITapGestureRecognizer *)recognizer;
- (void)pressed:(UILongPressGestureRecognizer *)recognizer;
- (void)prepareForReuse;

@end

#endif
