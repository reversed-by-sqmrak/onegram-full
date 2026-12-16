#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

@interface OGPluginCommentCell : NSObject

+ (CGFloat)heightForDescription:(NSDictionary *)description width:(CGFloat)width;
+ (void)configureCell:(id)cell description:(NSDictionary *)description width:(CGFloat)width;

@end

#endif
