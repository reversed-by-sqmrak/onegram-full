#import "TGOnegramAppIcons.h"

#import <spawn.h>
#import <sys/wait.h>
#import <unistd.h>

#import "TGOnegramAppIcon.h"

extern char **environ;

@interface UIApplication (TGOnegramAlternateIcon)
- (BOOL)supportsAlternateIcons;
- (NSString *)alternateIconName;
- (void)setAlternateIconName:(NSString *)alternateIconName completionHandler:(void (^)(NSError *error))completionHandler;
@end

static NSArray *TGOnegramAppIconFileNames(void)
{
    static NSArray *names = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        names = @[
            @"Icon.png",
            @"Icon@2x.png",
            @"Icon-40.png",
            @"Icon-40@2x.png",
            @"Icon-40@3x.png",
            @"Icon-57.png",
            @"Icon-60@2x.png",
            @"Icon-60@3x.png",
            @"Icon-72.png",
            @"Icon-72@2x.png",
            @"Icon-76.png",
            @"Icon-76@2x.png",
            @"Icon-87.png",
            @"Icon-167.png",
            @"Icon-Small@2x.png"
        ];
    });
    return names;
}

static dispatch_queue_t TGOnegramAppIconQueue(void)
{
    static dispatch_queue_t queue = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        queue = dispatch_queue_create("org.onegram.appicons", DISPATCH_QUEUE_SERIAL);
    });
    return queue;
}

static void TGOnegramRunProcess(const char *path, char *const argv[])
{
    pid_t pid = 0;
    if (posix_spawn(&pid, path, NULL, NULL, argv, environ) == 0)
    {
        int status = 0;
        while (waitpid(pid, &status, 0) == -1 && errno == EINTR)
        {
        }
    }
}

static NSString *TGOnegramAppIconDirectory(NSString *identifier)
{
    return [[[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"AppIcons"] stringByAppendingPathComponent:identifier ?: @""];
}

@implementation TGOnegramAppIcons

+ (NSDictionary *)manifest
{
    static NSDictionary *manifest = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        NSString *path = [[NSBundle mainBundle] pathForResource:@"AppIcons" ofType:@"plist"];
        manifest = path != nil ? [NSDictionary dictionaryWithContentsOfFile:path] : nil;
        if (manifest == nil)
            manifest = @{};
    });
    return manifest;
}

+ (NSString *)defaultIdentifier
{
    return [self manifest][@"Default"];
}

+ (NSArray *)icons
{
    static NSArray *icons = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        NSMutableArray *result = [[NSMutableArray alloc] init];
        NSString *defaultIdentifier = [self defaultIdentifier];
        for (NSDictionary *dictionary in [self manifest][@"Icons"])
        {
            if (![dictionary isKindOfClass:[NSDictionary class]])
                continue;
            TGOnegramAppIcon *icon = [[TGOnegramAppIcon alloc] initWithDictionary:dictionary defaultIdentifier:defaultIdentifier];
            if (icon != nil)
                [result addObject:icon];
        }
        icons = result;
    });
    return icons;
}

+ (TGOnegramAppIcon *)iconWithIdentifier:(NSString *)identifier
{
    for (TGOnegramAppIcon *icon in [self icons])
    {
        if ([icon.identifier isEqualToString:identifier])
            return icon;
    }
    return nil;
}

+ (bool)nativeSwitchingAvailable
{
    UIApplication *application = [UIApplication sharedApplication];
    return [application respondsToSelector:NSSelectorFromString(@"setAlternateIconName:completionHandler:")] &&
        [application respondsToSelector:NSSelectorFromString(@"supportsAlternateIcons")] &&
        [application supportsAlternateIcons];
}

+ (bool)rewriteSwitchingAvailable
{
    NSString *bundlePath = [NSBundle mainBundle].bundlePath;
    NSString *firstFileName = TGOnegramAppIconFileNames().firstObject;
    NSString *firstPath = [bundlePath stringByAppendingPathComponent:firstFileName];
    return access(bundlePath.fileSystemRepresentation, W_OK) == 0 &&
        access(firstPath.fileSystemRepresentation, W_OK) == 0 &&
        access("/usr/bin/uicache", X_OK) == 0;
}

+ (int)switching
{
    if ([self icons].count < 2)
        return 0;
    if ([self nativeSwitchingAvailable])
        return 1;
    if ([self rewriteSwitchingAvailable])
        return 2;
    return 0;
}

+ (TGOnegramAppIcon *)currentIcon
{
    NSString *identifier = nil;
    if ([self nativeSwitchingAvailable])
    {
        NSString *alternateIconName = [UIApplication sharedApplication].alternateIconName;
        if ([alternateIconName hasPrefix:@"AppIcon"])
            identifier = [alternateIconName substringFromIndex:@"AppIcon".length];
    }
    else
    {
        identifier = [[NSUserDefaults standardUserDefaults] objectForKey:@"TGOnegramAppIcon"];
    }

    TGOnegramAppIcon *icon = identifier != nil ? [self iconWithIdentifier:identifier] : nil;
    if (icon == nil)
        icon = [self iconWithIdentifier:[self defaultIdentifier]];
    return icon;
}

+ (void)storeSelection:(TGOnegramAppIcon *)icon
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (icon.isDefault)
        [defaults removeObjectForKey:@"TGOnegramAppIcon"];
    else
        [defaults setObject:icon.identifier forKey:@"TGOnegramAppIcon"];
    [defaults synchronize];
}

+ (bool)bundleShowsIcon:(TGOnegramAppIcon *)icon
{
    NSData *currentData = [NSData dataWithContentsOfFile:[[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"Icon-60@2x.png"]];
    NSData *iconData = [NSData dataWithContentsOfFile:[TGOnegramAppIconDirectory(icon.identifier) stringByAppendingPathComponent:@"Icon-60@2x.png"]];
    return currentData != nil && iconData != nil && [currentData isEqualToData:iconData];
}

+ (bool)writeIconFilesFromIdentifier:(NSString *)identifier
{
    NSString *bundlePath = [NSBundle mainBundle].bundlePath;
    NSString *directory = TGOnegramAppIconDirectory(identifier);
    for (NSString *fileName in TGOnegramAppIconFileNames())
    {
        NSData *data = [NSData dataWithContentsOfFile:[directory stringByAppendingPathComponent:fileName]];
        if (data == nil)
            return false;
        if (![data writeToFile:[bundlePath stringByAppendingPathComponent:fileName] atomically:true])
            return false;
    }
    return true;
}

+ (bool)rewriteBundleWithIcon:(TGOnegramAppIcon *)icon previous:(TGOnegramAppIcon *)previous
{
    if ([self writeIconFilesFromIdentifier:icon.identifier])
    {
        char *arguments[] = { (char *)"/usr/bin/uicache", NULL };
        TGOnegramRunProcess("/usr/bin/uicache", arguments);
        return true;
    }
    if (previous != nil)
        [self writeIconFilesFromIdentifier:previous.identifier];
    return false;
}

+ (void)selectIcon:(TGOnegramAppIcon *)icon completion:(void (^)(bool success))completion
{
    void (^handler)(bool) = [completion copy];
    switch ([self switching])
    {
        case 2:
        {
            TGOnegramAppIcon *current = [self currentIcon];
            dispatch_async(TGOnegramAppIconQueue(), ^
            {
                if ([self rewriteBundleWithIcon:icon previous:current])
                    [self storeSelection:icon];
                if (handler != nil)
                    handler(true);
            });
            break;
        }
        case 1:
        {
            NSString *alternateIconName = icon.isDefault ? nil : [@"AppIcon" stringByAppendingString:icon.identifier];
            [[UIApplication sharedApplication] setAlternateIconName:alternateIconName completionHandler:^(NSError *error)
            {
                if (error == nil)
                    [self storeSelection:icon];
                if (handler != nil)
                    handler(error == nil);
            }];
            break;
        }
        default:
            if (handler != nil)
                handler(false);
            break;
    }
}

+ (void)restoreSelectedIconIfNeeded
{
    if ([self nativeSwitchingAvailable])
        return;
    NSString *identifier = [[NSUserDefaults standardUserDefaults] objectForKey:@"TGOnegramAppIcon"];
    if (identifier == nil)
        return;
    TGOnegramAppIcon *icon = [self iconWithIdentifier:identifier];
    if (icon == nil || icon.isDefault)
        return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10.0 * NSEC_PER_SEC)), TGOnegramAppIconQueue(), ^
    {
        if ([self rewriteSwitchingAvailable] && ![self bundleShowsIcon:icon])
            [self rewriteBundleWithIcon:icon previous:[self iconWithIdentifier:[self defaultIdentifier]]];
    });
}

+ (bool)canRestartHomeScreen
{
    return access("/usr/bin/killall", X_OK) == 0;
}

+ (void)restartHomeScreen
{
    dispatch_async(TGOnegramAppIconQueue(), ^
    {
        char *arguments[] = { (char *)"/usr/bin/killall", (char *)"SpringBoard", NULL };
        TGOnegramRunProcess("/usr/bin/killall", arguments);
    });
}

@end
