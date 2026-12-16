#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginProfileViewer : UIViewController <UIScrollViewDelegate>

@property (nonatomic, copy) NSArray *sources;
@property (nonatomic, copy) NSDictionary *labels;
@property (nonatomic, strong) UIScrollView *pages;
@property (nonatomic, strong) NSMutableDictionary *visiblePages;
@property (nonatomic, strong) UIButton *saveButton;
@property (nonatomic) NSUInteger selected;
@property (nonatomic) NSUInteger generation;
@property (nonatomic) BOOL closed;
@property (nonatomic) BOOL saving;
@property (nonatomic) float pageWidth;

+ (OGPluginProfileViewer *)presentMedia:(NSArray *)sources atIndex:(NSUInteger)index labels:(NSDictionary *)labels;

@end

#endif
