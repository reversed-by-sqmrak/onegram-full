#import "TGCollectionMenuController.h"

@interface TGVLESSPremiumCountriesController : TGCollectionMenuController

@property (nonatomic, copy) void (^picked)(NSString *code);

- (instancetype)initWithCountries:(NSArray *)countries current:(NSString *)current;
- (void)countryPressed:(id)sender;

@end
