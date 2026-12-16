#import "OGPluginMediaCompression.h"

#if OG_PLUGINS_AVAILABLE

#import "OGMediaCompressionTask.h"

@implementation OGPluginMediaCompression

+ (id)compressVideo:(NSString *)path options:(NSDictionary *)options completion:(void (^)(NSString *path, NSString *error))completion
{
    if (![NSThread isMainThread] || ![path isKindOfClass:[NSString class]] || ![options isKindOfClass:[NSDictionary class]] || completion == nil)
        return nil;
    id item = options[@"path"];
    if (![item isKindOfClass:[NSString class]])
        return nil;
    NSString *destination = item;
    if (!path.isAbsolutePath || !destination.isAbsolutePath)
        return nil;
    if (![[destination.pathExtension lowercaseString] isEqualToString:@"mp4"])
        return nil;
    NSString *home = [[NSHomeDirectory() stringByResolvingSymlinksInPath] stringByAppendingString:@"/"];
    NSString *sourcePath = [[path stringByStandardizingPath] stringByResolvingSymlinksInPath];
    NSString *destinationPath = [[destination stringByStandardizingPath] stringByResolvingSymlinksInPath];
    if (![sourcePath hasPrefix:home] || ![destinationPath hasPrefix:home])
        return nil;
    NSFileManager *fileManager = [NSFileManager defaultManager];
    if ([fileManager fileExistsAtPath:destination])
        return nil;
    NSDictionary *attributes = [fileManager attributesOfItemAtPath:sourcePath error:NULL];
    if (attributes == nil)
        return nil;
    unsigned long long size = [attributes fileSize];
    if (size == 0 || size > 0x6000000)
        return nil;
    OGMediaCompressionTask *task = [[OGMediaCompressionTask alloc] init];
    task.source = sourcePath;
    task.destination = destination;
    task.includeAudio = [options[@"include_audio"] boolValue];
    task.completion = completion;
    [task start];
    return task;
}

@end

#endif
