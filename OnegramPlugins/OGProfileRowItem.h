#import "OGPlugins.h"
#import <UIKit/UIKit.h>

#if OG_PLUGINS_AVAILABLE

#import "../Telegraph/TGCollectionItem.h"

@class OGProfileRowView;

@interface OGProfileRowItem : TGCollectionItem

@property (nonatomic, weak) UIViewController *controller;
@property (nonatomic, copy) NSDictionary *rowData;

- (instancetype)init;
- (Class)itemViewClass;
- (CGSize)itemSizeForContainerSize:(CGSize)containerSize;
- (void)bindView:(TGCollectionItemView *)view;
- (void)unbindView;

@end

#endif
