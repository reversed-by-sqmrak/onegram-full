#import "TGVLESSPremiumCountriesController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGCheckCollectionItem.h"

@implementation TGVLESSPremiumCountriesController
{
    NSArray *_items;
    NSArray *_codes;
}

- (instancetype)initWithCountries:(NSArray *)countries current:(NSString *)current
{
    self = [super init];
    if (self != nil)
    {
        [self setTitleText:TGLocalized(@"VLESS.PremiumCountries")];

        NSMutableArray *items = [[NSMutableArray alloc] init];
        NSMutableArray *codes = [[NSMutableArray alloc] init];
        for (NSDictionary *country in countries)
        {
            TGCheckCollectionItem *item = [[TGCheckCollectionItem alloc] initWithTitle:country[@"name"] action:@selector(countryPressed:)];
            item.deselectAutomatically = true;
            item.isChecked = [country[@"code"] isEqualToString:current];
            [items addObject:item];
            [codes addObject:country[@"code"]];
        }
        _items = items;
        _codes = codes;

        TGCollectionMenuSection *section = [[TGCollectionMenuSection alloc] initWithItems:items];
        UIEdgeInsets insets = section.insets;
        insets.top = 32.0f;
        section.insets = insets;
        [self.menuSections addSection:section];
    }
    return self;
}

- (void)countryPressed:(TGCheckCollectionItem *)item
{
    NSUInteger index = [_items indexOfObjectIdenticalTo:item];
    if (index == NSNotFound)
        return;

    if (!item.isChecked && _picked != nil)
    {
        NSString *code = _codes[index];
        _picked(code);
    }
    [self.navigationController popViewControllerAnimated:true];
}

@end
