#import "TGCollectionMenuController.h"

@interface TGVLESSServersController : TGCollectionMenuController

@property (nonatomic) bool enablesVLESSAfterAddingServers;
@property (nonatomic, copy) void (^dismissed)(void);

- (instancetype)initModal:(bool)modal;

+ (NSString *)selectedServerTitle;
+ (NSString *)formattedBytes:(long long)bytes;
+ (NSString *)formattedDate:(NSDate *)date;
+ (bool)isImportablePayload:(NSString *)text;
+ (bool)isSubscriptionPayload:(NSString *)text;

@end
