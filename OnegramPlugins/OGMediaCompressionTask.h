#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@class AVAssetExportSession;

@interface OGMediaCompressionTask : NSObject

@property (nonatomic, copy) NSString *source;
@property (nonatomic) BOOL includeAudio;
@property (nonatomic, strong) AVAssetExportSession *exporter;
@property (nonatomic, copy) NSString *destination;
@property (atomic) BOOL cancelled;
@property (nonatomic, copy) void (^completion)(NSString *path, NSString *error);
@property (atomic) BOOL finished;

- (void)complete:(NSString *)path error:(NSString *)error;
- (void)prepare;
- (void)start;
- (void)cancel;

@end

#endif
