#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>
#import <ImageIO/ImageIO.h>

@class OGPluginSceneView;
@class AVAssetWriterInputPixelBufferAdaptor;
@class AVAssetWriterInput;
@class AVAssetWriter;

@interface OGCaptureSession : NSObject

@property (nonatomic, strong) OGPluginSceneView *scene;
@property (nonatomic, strong) UIView *surface;
@property (nonatomic, strong) NSOperationQueue *encoder;
@property (nonatomic, strong) NSString *destination;
@property (nonatomic, strong) NSString *temporary;
@property (nonatomic, strong) NSString *format;
@property (nonatomic, copy) void (^completion)(NSString *path);
@property (nonatomic) CGSize size;
@property (nonatomic) unsigned int fps;
@property (nonatomic) unsigned int count;
@property (nonatomic) unsigned int index;
@property (nonatomic) double started;
@property (nonatomic) double waitingSince;
@property (nonatomic) unsigned int waitingIndex;
@property (atomic) BOOL cancelled;
@property (atomic) BOOL finished;
@property (nonatomic, strong) NSMutableData *apng;
@property (nonatomic) unsigned int sequence;
@property (nonatomic) CGImageDestinationRef gif;
@property (nonatomic, strong) AVAssetWriter *writer;
@property (nonatomic, strong) AVAssetWriterInput *writerInput;
@property (nonatomic, strong) AVAssetWriterInputPixelBufferAdaptor *adaptor;

- (void)begin;
- (void)step;
- (BOOL)appendAPNG:(CGImageRef)image index:(unsigned int)index;
- (BOOL)appendVideo:(CGImageRef)image index:(unsigned int)index;
- (void)encodeImage:(CGImageRef)image index:(unsigned int)index;
- (void)finishWithError:(NSString *)error;
- (void)cancel;

@end

#endif
