#import <Foundation/Foundation.h>

@class TGOnegramAppIcon;

@interface TGOnegramAppIcons : NSObject

+ (NSDictionary *)manifest;
+ (NSString *)defaultIdentifier;
+ (NSArray *)icons;
+ (TGOnegramAppIcon *)iconWithIdentifier:(NSString *)identifier;
+ (bool)nativeSwitchingAvailable;
+ (bool)rewriteSwitchingAvailable;
+ (int)switching;
+ (TGOnegramAppIcon *)currentIcon;
+ (void)storeSelection:(TGOnegramAppIcon *)icon;
+ (bool)bundleShowsIcon:(TGOnegramAppIcon *)icon;
+ (bool)writeIconFilesFromIdentifier:(NSString *)identifier;
+ (bool)rewriteBundleWithIcon:(TGOnegramAppIcon *)icon previous:(TGOnegramAppIcon *)previous;
+ (void)selectIcon:(TGOnegramAppIcon *)icon completion:(void (^)(bool success))completion;
+ (void)restoreSelectedIconIfNeeded;
+ (bool)canRestartHomeScreen;
+ (void)restartHomeScreen;

@end
