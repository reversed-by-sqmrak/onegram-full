#import "VLESSCertificateTrust.h"
#import "VLESSConfig.h"

static NSString * const kVLECertificateTrustDefaultsKey = @"OnegramVLESSCertificateTrust";

@implementation VLESSCertificateTrust {
    NSMutableDictionary *_trusted;
    NSMutableDictionary *_changed;
}

+ (VLESSCertificateTrust *)shared {
    static VLESSCertificateTrust *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        instance = [[VLESSCertificateTrust alloc] init];
    });
    return instance;
}

+ (BOOL)appliesToConfig:(VLESSConfig *)config {
    if (![config allowInsecure]) return NO;
    if ([[config pinnedCertificate] length] != 0) return NO;
    if ([[config host] length] == 0) return NO;
    if ([config protocol] == 7) return NO;
    if ([config security] != VLSecurityTLS) return NO;
    return [config protocol] != 6;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        id stored = [defaults objectForKey:kVLECertificateTrustDefaultsKey];
        id trusted = [stored isKindOfClass:[NSDictionary class]] ? [stored objectForKey:@"trusted"] : nil;
        id changed = [stored isKindOfClass:[NSDictionary class]] ? [stored objectForKey:@"changed"] : nil;
        if (![trusted isKindOfClass:[NSDictionary class]]) trusted = [NSDictionary dictionary];
        if (![changed isKindOfClass:[NSDictionary class]]) changed = [NSDictionary dictionary];
        _trusted = [[NSMutableDictionary alloc] initWithDictionary:trusted];
        _changed = [[NSMutableDictionary alloc] initWithDictionary:changed];
    }
    return self;
}

- (void)dealloc {
    [_trusted release];
    [_changed release];
    [super dealloc];
}

- (NSString *)keyForConfig:(VLESSConfig *)config {
    if (![VLESSCertificateTrust appliesToConfig:config]) return nil;
    NSString *serverName = [config sni];
    if (serverName.length == 0) serverName = [config host];
    return [NSString stringWithFormat:@"%@|%u|%@", [[config host] lowercaseString],
            (unsigned)[config port], [serverName lowercaseString]];
}

- (void)save {
    NSDictionary *state = [NSDictionary dictionaryWithObjectsAndKeys:
        [[_trusted copy] autorelease], @"trusted",
        [[_changed copy] autorelease], @"changed", nil];
    [[NSUserDefaults standardUserDefaults] setObject:state forKey:kVLECertificateTrustDefaultsKey];
}

- (NSString *)rememberedCertificateForConfig:(VLESSConfig *)config {
    NSString *key = [self keyForConfig:config];
    if (!key) return nil;
    @synchronized (self) {
        return [[[_trusted objectForKey:key] retain] autorelease];
    }
}

- (BOOL)acceptCertificate:(NSString *)certificate forConfig:(VLESSConfig *)config verified:(BOOL)verified {
    NSString *key = [self keyForConfig:config];
    if (!key) return YES;
    if (certificate.length != 64) return NO;
    @synchronized (self) {
        NSString *remembered = [_trusted objectForKey:key];
        NSString *changed = [_changed objectForKey:key];
        if ([remembered isEqualToString:certificate] && changed == nil) return YES;
        if (remembered != nil && ![remembered isEqualToString:certificate] && !verified) {
            if (![changed isEqualToString:certificate]) {
                [_changed setObject:certificate forKey:key];
                [self save];
            }
            return NO;
        }
        [_trusted setObject:certificate forKey:key];
        [_changed removeObjectForKey:key];
        [self save];
        return YES;
    }
}

- (void)recordChangedCertificate:(NSString *)certificate forConfig:(VLESSConfig *)config {
    NSString *key = [self keyForConfig:config];
    if (!key || certificate.length != 64) return;
    @synchronized (self) {
        NSString *changed = [_changed objectForKey:key];
        if (![changed isEqualToString:certificate]) {
            [_changed setObject:certificate forKey:key];
            [self save];
        }
    }
}

- (BOOL)hasChangedCertificateForConfig:(VLESSConfig *)config {
    NSString *key = [self keyForConfig:config];
    if (!key) return NO;
    @synchronized (self) {
        return [_changed objectForKey:key] != nil;
    }
}

- (void)trustChangedCertificateForConfig:(VLESSConfig *)config {
    NSString *key = [self keyForConfig:config];
    if (!key) return;
    @synchronized (self) {
        NSString *changed = [_changed objectForKey:key];
        if (changed != nil) {
            [_trusted setObject:changed forKey:key];
            [_changed removeObjectForKey:key];
            [self save];
        }
    }
}

- (void)forgetConfig:(VLESSConfig *)config {
    NSString *key = [self keyForConfig:config];
    if (!key) return;
    @synchronized (self) {
        if ([_trusted objectForKey:key] != nil || [_changed objectForKey:key] != nil) {
            [_trusted removeObjectForKey:key];
            [_changed removeObjectForKey:key];
            [self save];
        }
    }
}

@end
