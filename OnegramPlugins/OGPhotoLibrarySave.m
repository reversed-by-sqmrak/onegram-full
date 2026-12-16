#import "OGPhotoLibrarySave.h"

#if OG_PLUGINS_AVAILABLE

static NSMutableSet *OGPhotoLibrarySaveStorage = nil;
static dispatch_once_t OGPhotoLibrarySaveStorageOnce;

NSMutableSet *OGPhotoLibrarySaveActiveObjects(void)
{
    dispatch_once(&OGPhotoLibrarySaveStorageOnce, ^
    {
        OGPhotoLibrarySaveStorage = [[NSMutableSet alloc] init];
    });
    return OGPhotoLibrarySaveStorage;
}

@implementation OGPhotoLibrarySave

- (void)finish:(NSError *)error
{
    void (^completion)(NSString *) = self.completion;
    if (completion != nil)
        completion(error != nil ? error.localizedDescription : nil);
    self.completion = nil;
    [OGPhotoLibrarySaveActiveObjects() removeObject:self];
}

- (void)image:(id)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo
{
    [self finish:error];
}

- (void)video:(id)video didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo
{
    [self finish:error];
}

@end

#endif
