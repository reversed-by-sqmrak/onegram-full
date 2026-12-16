#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

FOUNDATION_EXPORT NSMutableSet *OGPhotoLibrarySaveActiveObjects(void);

@interface OGPhotoLibrarySave : NSObject

@property (nonatomic, copy) void (^completion)(NSString *error);

- (void)finish:(NSError *)error;
- (void)image:(id)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo;
- (void)video:(id)video didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo;

@end

#endif
