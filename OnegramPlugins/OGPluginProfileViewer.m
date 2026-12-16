#import "OGPluginProfileViewer.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import <ImageIO/ImageIO.h>
#import "../Telegraph/OGStickerWorker.h"
#import "OGProfileSupport.h"

@interface OGPluginProfileViewer ()
{
    float _pageWidth;
    BOOL _saving;
    BOOL _closed;
    NSUInteger _generation;
    NSMutableDictionary *_visiblePages;
    NSDictionary *_labels;
    UIButton *_saveButton;
    NSArray *_sources;
    UIScrollView *_pages;
    NSUInteger _selected;
}

@end

static UIImage *OGPluginProfileViewerImage(NSString *path)
{
    NSURL *url = [NSURL fileURLWithPath:path];
    CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (source == NULL)
        return nil;
    NSDictionary *options = @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize: @1440,
        (id)kCGImageSourceCreateThumbnailWithTransform: @YES
    };
    CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (image == NULL)
        return nil;
    UIImage *result = [UIImage imageWithCGImage:image];
    CGImageRelease(image);
    return result;
}

@implementation OGPluginProfileViewer

+ (OGPluginProfileViewer *)presentMedia:(NSArray *)sources atIndex:(NSUInteger)index labels:(NSDictionary *)labels
{
    if (![NSThread isMainThread] || ![sources isKindOfClass:[NSArray class]] || sources.count == 0 || sources.count > 0x20 || index >= sources.count)
        return nil;
    NSString *home = [[NSHomeDirectory() stringByStandardizingPath] stringByResolvingSymlinksInPath];
    NSString *homePrefix = [home stringByAppendingString:@"/"];
    for (id item in sources)
    {
        if (![item isKindOfClass:[NSDictionary class]])
            return nil;
        id path = item[@"path"];
        if (![path isKindOfClass:[NSString class]] || ![path isAbsolutePath])
            return nil;
        NSString *resolved = [[path stringByStandardizingPath] stringByResolvingSymlinksInPath];
        if (![resolved hasPrefix:homePrefix])
            return nil;
        if (![[NSFileManager defaultManager] fileExistsAtPath:resolved])
            return nil;
    }
    UIViewController *presenter = [UIApplication sharedApplication].keyWindow.rootViewController;
    if (presenter == nil)
        return nil;
    while (presenter.presentedViewController != nil)
        presenter = presenter.presentedViewController;
    OGPluginProfileViewer *viewer = [[OGPluginProfileViewer alloc] init];
    viewer.sources = [sources copy];
    viewer.labels = [labels isKindOfClass:[NSDictionary class]] ? [labels copy] : @{};
    viewer.selected = index;
    viewer.modalPresentationStyle = UIModalPresentationFullScreen;
    [presenter presentViewController:viewer animated:true completion:nil];
    return viewer;
}

- (void)loadView
{
    UIView *root = [[UIView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    root.backgroundColor = [UIColor blackColor];
    self.view = root;
    self.visiblePages = [[NSMutableDictionary alloc] init];
    UIScrollView *pages = [[UIScrollView alloc] initWithFrame:root.bounds];
    pages.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    pages.pagingEnabled = true;
    pages.showsHorizontalScrollIndicator = false;
    pages.delegate = self;
    [root addSubview:pages];
    self.pages = pages;
    UIButton *closeButton = [UIButton buttonWithType:UIButtonTypeCustom];
    closeButton.frame = CGRectMake(12.0f, 20.0f, 64.0f, 44.0f);
    closeButton.autoresizingMask = UIViewAutoresizingFlexibleRightMargin;
    NSString *closeTitle = self.labels[@"close"];
    [closeButton setTitle:closeTitle != nil ? closeTitle : @"Close" forState:UIControlStateNormal];
    [closeButton addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    [root addSubview:closeButton];
    UIButton *saveButton = [UIButton buttonWithType:UIButtonTypeCustom];
    saveButton.frame = CGRectMake(40.0f, root.bounds.size.height - 70.0f, root.bounds.size.width - 80.0f, 48.0f);
    saveButton.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    saveButton.layer.cornerRadius = 24.0f;
    saveButton.backgroundColor = [UIColor colorWithRed:0.19f green:0.47f blue:0.85f alpha:1.0f];
    NSString *saveTitle = self.labels[@"save"];
    [saveButton setTitle:saveTitle != nil ? saveTitle : @"Save to Photos" forState:UIControlStateNormal];
    [saveButton addTarget:self action:@selector(saveCurrent) forControlEvents:UIControlEventTouchUpInside];
    [root addSubview:saveButton];
    self.saveButton = saveButton;
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    [self updatePages];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    if (self.pages == nil)
        return;
    CGFloat width = MAX(1.0f, self.pages.bounds.size.width);
    CGFloat height = self.pages.bounds.size.height;
    if (height <= 1.0f)
        height = 1.0f;
    self.pages.contentSize = CGSizeMake(width * (CGFloat)self.sources.count, height);
    if (fabsf(self.pageWidth - (float)width) > 0.5f)
    {
        self.pages.contentOffset = CGPointMake(width * (CGFloat)self.selected, 0.0f);
        self.pageWidth = (float)width;
    }
    for (NSNumber *key in self.visiblePages)
    {
        UIView *page = self.visiblePages[key];
        CGFloat pageIndex = (CGFloat)[key unsignedIntegerValue];
        page.frame = CGRectMake(width * pageIndex, 0.0f, width, height);
        UIView *content = [page viewWithTag:9001];
        content.frame = page.bounds;
    }
}

- (void)showPage:(NSUInteger)index
{
    if (self.sources.count <= index)
        return;
    NSNumber *key = @(index);
    if (self.visiblePages[key] != nil)
        return;
    CGRect bounds = self.pages != nil ? self.pages.bounds : CGRectZero;
    UIScrollView *page = [[UIScrollView alloc] initWithFrame:CGRectMake((CGFloat)index * bounds.size.width, 0.0f, bounds.size.width, bounds.size.height)];
    page.minimumZoomScale = 1.0f;
    page.maximumZoomScale = 2.0f;
    page.panGestureRecognizer.enabled = false;
    page.delegate = self;
    page.showsHorizontalScrollIndicator = false;
    page.showsVerticalScrollIndicator = false;
    NSDictionary *source = self.sources[index];
    NSString *format = [source[@"format"] lowercaseString];
    UIView *content = nil;
    if ([@[@"gif", @"webp", @"apng", @"tgs", @"webm"] containsObject:format])
    {
        float width = MAX(1.0f, [source[@"width"] floatValue]);
        float height = MAX(1.0f, [source[@"height"] floatValue]);
        NSDictionary *description = @{
            @"size": @[@(width), @(height)],
            @"layers": @[@{
                @"kind": @"image",
                @"path": source[@"path"] ?: @"",
                @"format": format,
                @"fit": @"contain",
                @"frame": @[@0, @0, @(bounds.size.width), @(bounds.size.height)]
            }]
        };
        content = (UIView *)OGProfileSceneViewWithDescription(description);
    }
    else
    {
        UIImageView *imageView = [[UIImageView alloc] initWithFrame:bounds];
        imageView.contentMode = UIViewContentModeScaleAspectFit;
        NSString *path = source[@"path"];
        NSUInteger generation = self.generation;
        __weak OGPluginProfileViewer *weakSelf = self;
        [[OGStickerWorker preparationWorker] perform:^
        {
            UIImage *image = OGPluginProfileViewerImage(path);
            dispatch_async(dispatch_get_main_queue(), ^
            {
                OGPluginProfileViewer *strongSelf = weakSelf;
                if (strongSelf == nil || strongSelf.closed || strongSelf.generation != generation)
                    return;
                imageView.image = image;
            });
        }];
        content = imageView;
    }
    content.tag = 9001;
    content.frame = bounds;
    content.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [page addSubview:content];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTapped:)];
    tap.numberOfTapsRequired = 2;
    [page addGestureRecognizer:tap];
    [self.pages addSubview:page];
    self.visiblePages[key] = page;
}

- (void)updatePages
{
    if (self.closed || self.sources.count == 0)
        return;
    CGFloat width = self.pages != nil ? self.pages.bounds.size.width : 0.0f;
    CGFloat height = self.pages != nil ? self.pages.bounds.size.height : 0.0f;
    if (width < 1.0f)
        width = 1.0f;
    if (height < 1.0f)
        height = 1.0f;
    CGFloat offset = self.pages != nil ? self.pages.contentOffset.x + width * 0.5f : 0.0f;
    NSUInteger selected = (NSUInteger)floorf(offset / width);
    if (selected > self.sources.count - 1)
        selected = self.sources.count - 1;
    self.selected = selected;
    NSString *format = [self.sources[selected][@"format"] lowercaseString];
    bool animated = [@[@"gif", @"apng", @"webp", @"tgs", @"webm"] containsObject:format];
    NSString *title = self.labels[animated ? @"saveFrame" : @"save"];
    if (title == nil)
        title = animated ? @"Save Frame" : @"Save to Photos";
    [self.saveButton setTitle:title forState:UIControlStateNormal];
    NSUInteger start = selected > 0 ? selected - 1 : selected;
    NSUInteger end = selected + 2;
    if (end > self.sources.count)
        end = self.sources.count;
    for (NSUInteger index = start; index < end; index++)
        [self showPage:index];
    for (NSNumber *key in self.visiblePages.allKeys)
    {
        NSUInteger index = [key unsignedIntegerValue];
        NSUInteger distance = index > selected ? index - selected : selected - index;
        if (distance < 2)
            continue;
        UIScrollView *page = self.visiblePages[key];
        UIView *content = [page viewWithTag:9001];
        if ([content isKindOfClass:NSClassFromString(@"OGPluginSceneView")])
            [(id<OGPluginSceneViewAccess>)content stop];
        [page removeFromSuperview];
        [self.visiblePages removeObjectForKey:key];
    }
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView
{
    if (scrollView == self.pages)
        return nil;
    return [scrollView viewWithTag:9001];
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView
{
    if (scrollView == self.pages)
        [self updatePages];
}

- (void)scrollViewDidZoom:(UIScrollView *)scrollView
{
    if (scrollView == self.pages)
        return;
    scrollView.panGestureRecognizer.enabled = scrollView.zoomScale > 1.01f;
}

- (void)doubleTapped:(UITapGestureRecognizer *)recognizer
{
    UIScrollView *page = (UIScrollView *)recognizer.view;
    if (page.zoomScale <= 1.01f)
    {
        UIView *content = [page viewWithTag:9001];
        CGPoint point = [recognizer locationInView:content];
        CGRect bounds = page.bounds;
        CGFloat width = bounds.size.width;
        CGFloat height = bounds.size.height;
        [page zoomToRect:CGRectMake(point.x - width * 0.25f, point.y - height * 0.25f, width * 0.5f, height * 0.5f) animated:true];
    }
    else
    {
        [page setZoomScale:1.0f animated:true];
    }
}

- (void)saveCurrent
{
    if (self.saving || self.closed)
        return;
    NSDictionary *source = self.sources[self.selected];
    NSString *format = [source[@"format"] lowercaseString];
    if ([@[@"png", @"jpg", @"jpeg"] containsObject:format])
    {
        self.saving = true;
        self.saveButton.enabled = false;
        NSString *path = source[@"path"];
        NSUInteger generation = self.generation;
        __weak OGPluginProfileViewer *weakSelf = self;
        [[OGStickerWorker preparationWorker] perform:^
        {
            UIImage *image = OGPluginProfileViewerImage(path);
            dispatch_async(dispatch_get_main_queue(), ^
            {
                OGPluginProfileViewer *strongSelf = weakSelf;
                if (strongSelf == nil || strongSelf.generation != generation || strongSelf.closed)
                    return;
                if (image != nil)
                {
                    UIImageWriteToSavedPhotosAlbum(image, strongSelf, @selector(image:didFinishSavingWithError:contextInfo:), NULL);
                }
                else
                {
                    NSError *error = [NSError errorWithDomain:@"OnegramProfileViewer" code:1 userInfo:nil];
                    [strongSelf image:nil didFinishSavingWithError:error contextInfo:NULL];
                }
            });
        }];
        return;
    }
    UIScrollView *page = self.visiblePages[@(self.selected)];
    UIView *content = [page viewWithTag:9001];
    if (content == nil)
        return;
    UIGraphicsBeginImageContextWithOptions(content.bounds.size, false, 1.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    [content.layer renderInContext:context];
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (image != nil)
    {
        self.saving = true;
        self.saveButton.enabled = false;
        UIImageWriteToSavedPhotosAlbum(image, self, @selector(image:didFinishSavingWithError:contextInfo:), NULL);
    }
}

- (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo
{
    self.saving = false;
    self.saveButton.enabled = true;
    if (error == nil || self.closed)
        return;
    NSString *title = self.labels[@"error"];
    if (title == nil)
        title = @"Unable to save";
    NSString *cancel = self.labels[@"ok"];
    if (cancel == nil)
        cancel = @"OK";
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:title message:error.localizedDescription delegate:nil cancelButtonTitle:cancel otherButtonTitles:nil];
    [alert show];
}

- (void)close
{
    if (self.closed)
        return;
    self.closed = true;
    self.generation++;
    for (UIView *page in self.visiblePages.allValues)
    {
        UIView *content = [page viewWithTag:9001];
        if ([content isKindOfClass:NSClassFromString(@"OGPluginSceneView")])
            [(id<OGPluginSceneViewAccess>)content stop];
    }
    [self.visiblePages removeAllObjects];
    [self dismissViewControllerAnimated:true completion:nil];
}

@end

#endif
