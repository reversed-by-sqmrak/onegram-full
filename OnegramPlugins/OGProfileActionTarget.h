#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGProfileActionTarget : NSObject

@property (nonatomic, weak) UIViewController *controller;
@property (nonatomic, strong) NSDictionary *dragEntry;
@property (nonatomic) CGPoint dragPoint;
@property (nonatomic) CGRect dragFrame;
@property (nonatomic) BOOL resizing;

- (NSDictionary *)entryAt:(CGPoint)point frame:(CGRect *)frame;
- (void)hit:(id)recognizer name:(NSString *)name;
- (void)tap:(UITapGestureRecognizer *)recognizer;
- (void)longPress:(UILongPressGestureRecognizer *)recognizer;
- (void)headerTap:(UITapGestureRecognizer *)recognizer;
- (void)pressAction:(NSString *)action;
- (void)paletteTapped;
- (void)presetsTapped;
- (void)profileControl:(UIView *)sender;

@end

#endif
