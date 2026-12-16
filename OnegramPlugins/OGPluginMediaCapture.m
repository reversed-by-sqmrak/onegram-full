#import "OGPluginMediaCapture.h"

#if OG_PLUGINS_AVAILABLE

#import "OGCaptureSession.h"
#import "OGPhotoLibrarySave.h"
#import "OGProfileSupport.h"

static NSString *OGPluginMediaCaptureResolvedPath(NSString *path)
{
    NSString *resolved = [[path stringByStandardizingPath] stringByResolvingSymlinksInPath];
    NSString *home = [[NSHomeDirectory() stringByResolvingSymlinksInPath] stringByAppendingString:@"/"];
    return [resolved hasPrefix:home] ? resolved : nil;
}

static id OGPluginMediaCaptureStart(id scene, UIView *surface, NSDictionary *options, void (^completion)(NSString *path))
{
    if (![NSThread isMainThread] || ![options isKindOfClass:[NSDictionary class]] || completion == nil)
        return nil;
    if (scene == nil && surface == nil)
        return nil;
    double width = [options[@"width"] doubleValue];
    double height = [options[@"height"] doubleValue];
    NSString *format = options[@"format"];
    id pathItem = options[@"path"];
    unsigned long long fps = [options[@"fps"] unsignedIntegerValue];
    unsigned long long count = [options[@"frames"] unsignedIntegerValue];
    if (![@[@"png", @"gif", @"apng", @"mov"] containsObject:format])
        return nil;
    if (![pathItem isKindOfClass:[NSString class]] || ![pathItem isAbsolutePath])
        return nil;
    if (width < 1.0 || height < 1.0 || width > 1024.0)
        return nil;
    if (fps == 0 || fps > 24 || count == 0 || count > 1440)
        return nil;
    if (width * height * (double)count > 629145600.0)
        return nil;
    NSString *path = OGPluginMediaCaptureResolvedPath(pathItem);
    if (path == nil)
        return nil;
    if ([[NSFileManager defaultManager] fileExistsAtPath:pathItem])
        return nil;
    OGCaptureSession *session = [[OGCaptureSession alloc] init];
    session.scene = scene;
    session.surface = surface;
    session.size = CGSizeMake((CGFloat)width, (CGFloat)height);
    session.format = format;
    session.destination = pathItem;
    session.fps = (NSUInteger)fps;
    session.count = (NSUInteger)count;
    session.completion = completion;
    [session begin];
    return session;
}

@implementation OGPluginMediaCapture

+ (id)captureDescription:(NSDictionary *)description options:(NSDictionary *)options completion:(void (^)(NSString *path))completion
{
    if (![description isKindOfClass:[NSDictionary class]] || ![NSThread isMainThread])
        return nil;
    id scene = OGProfileSceneViewWithDescription(description);
    if (scene == nil)
        return nil;
    return OGPluginMediaCaptureStart(scene, nil, options, completion);
}

+ (id)captureView:(UIView *)view options:(NSDictionary *)options completion:(void (^)(NSString *path))completion
{
    if (![view isKindOfClass:[UIView class]] || view.window == nil || view.hidden)
        return nil;
    return OGPluginMediaCaptureStart(nil, view, options, completion);
}

+ (BOOL)saveToPhotos:(NSString *)path completion:(void (^)(NSString *error))completion
{
    if (![NSThread isMainThread] || ![path isKindOfClass:[NSString class]] || completion == nil)
        return NO;
    NSString *resolved = OGPluginMediaCaptureResolvedPath(path);
    if (resolved == nil)
        return NO;
    NSFileManager *fileManager = [NSFileManager defaultManager];
    if (![fileManager fileExistsAtPath:resolved])
        return NO;
    NSString *extension = [[resolved pathExtension] lowercaseString];
    if (![extension isEqualToString:@"png"] && ![extension isEqualToString:@"mov"])
        return NO;
    UIImage *image = nil;
    if ([extension isEqualToString:@"png"])
    {
        image = [UIImage imageWithContentsOfFile:resolved];
        if (image == nil)
            return NO;
    }
    else if (!UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(resolved))
    {
        return NO;
    }
    OGPhotoLibrarySave *save = [[OGPhotoLibrarySave alloc] init];
    save.completion = completion;
    [OGPhotoLibrarySaveActiveObjects() addObject:save];
    if (image != nil)
        UIImageWriteToSavedPhotosAlbum(image, save, @selector(image:didFinishSavingWithError:contextInfo:), NULL);
    else
        UISaveVideoAtPathToSavedPhotosAlbum(resolved, save, @selector(video:didFinishSavingWithError:contextInfo:), NULL);
    return YES;
}

@end

#endif
