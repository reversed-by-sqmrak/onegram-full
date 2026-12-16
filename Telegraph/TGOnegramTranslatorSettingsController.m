#import "TGOnegramTranslatorSettingsController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGOnegramSettings.h"
#import "TGOnegramTranslator.h"

@implementation TGOnegramTranslatorSettingsController

- (instancetype)init
{
    return [super initWithTitle:TGLocalized(@"OnegramSettings.TranslateHeader")];
}

- (bool)rebuildsForSettingKey:(NSString *)key
{
    return [key hasPrefix:@"Onegram.Translator."];
}

- (NSArray *)buildSections
{
    __weak TGOnegramTranslatorSettingsController *weakSelf = self;
    NSMutableArray *items = [[NSMutableArray alloc] init];

    [items addObject:[self switchWithTitle:TGLocalized(@"OnegramSettings.TranslateButton") key:TGOnegramSettingTranslatorShowButton description:TGLocalized(@"OnegramSettings.TranslateButtonInfo")]];
    [items addObject:[self choiceWithTitle:TGLocalized(@"OnegramSettings.TranslateProvider") key:TGOnegramSettingTranslatorProvider options:[TGOnegramTranslator providerTitles] description:TGLocalized(@"OnegramSettings.TranslateProviderInfo")]];

    NSString *target = [TGOnegramSettings stringForKey:TGOnegramSettingTranslatorTargetLanguage];
    [items addObject:[self actionWithTitle:TGLocalized(@"OnegramSettings.TranslateTarget") variant:target.length == 0 ? TGLocalized(@"OnegramSettings.TranslateTargetApp") : [TGOnegramTranslator displayNameForLanguage:target] description:TGLocalized(@"OnegramSettings.TranslateTargetInfo") pressed:^
    {
        TGOnegramTranslatorSettingsController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        NSArray *codes = [TGOnegramTranslator languageCodes];
        NSMutableArray *options = [[NSMutableArray alloc] initWithObjects:TGLocalized(@"OnegramSettings.TranslateTargetApp"), nil];
        for (NSString *code in codes)
            [options addObject:[TGOnegramTranslator displayNameForLanguage:code]];
        NSString *current = [TGOnegramSettings stringForKey:TGOnegramSettingTranslatorTargetLanguage];
        NSUInteger index = [codes indexOfObject:current];
        [strongSelf pushChoiceWithTitle:TGLocalized(@"OnegramSettings.TranslateTarget") options:options selectedIndex:current.length == 0 || index == NSNotFound ? 0 : (NSInteger)index + 1 footer:nil completion:^(NSInteger selected)
        {
            [TGOnegramSettings setString:selected <= 0 ? @"" : codes[(NSUInteger)selected - 1] forKey:TGOnegramSettingTranslatorTargetLanguage];
        }];
    }]];

    NSArray *skipped = [TGOnegramSettings arrayForKey:TGOnegramSettingTranslatorSkipLanguages];
    [items addObject:[self actionWithTitle:TGLocalized(@"OnegramSettings.TranslateSkip") variant:skipped.count == 0 ? TGLocalized(@"OnegramSettings.None") : [[NSString alloc] initWithFormat:@"%d", (int)skipped.count] description:TGLocalized(@"OnegramSettings.TranslateSkipInfo") pressed:^
    {
        TGOnegramTranslatorSettingsController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        NSArray *codes = [TGOnegramTranslator languageCodes];
        NSMutableArray *options = [[NSMutableArray alloc] init];
        NSMutableIndexSet *selected = [[NSMutableIndexSet alloc] init];
        NSArray *current = [TGOnegramSettings arrayForKey:TGOnegramSettingTranslatorSkipLanguages];
        [codes enumerateObjectsUsingBlock:^(NSString *code, NSUInteger index, __unused BOOL *stop)
        {
            [options addObject:[TGOnegramTranslator displayNameForLanguage:code]];
            if ([current containsObject:code])
                [selected addIndex:index];
        }];
        [strongSelf pushMultipleChoiceWithTitle:TGLocalized(@"OnegramSettings.TranslateSkip") options:options selectedIndices:selected footer:TGLocalized(@"OnegramSettings.TranslateSkipInfo") completion:^(NSIndexSet *indices)
        {
            NSMutableArray *values = [[NSMutableArray alloc] init];
            [indices enumerateIndexesUsingBlock:^(NSUInteger index, __unused BOOL *stop)
            {
                [values addObject:codes[index]];
            }];
            [TGOnegramSettings setArray:values forKey:TGOnegramSettingTranslatorSkipLanguages];
        }];
    }]];

    TGOnegramTranslatorProvider provider = (TGOnegramTranslatorProvider)[TGOnegramSettings integerForKey:TGOnegramSettingTranslatorProvider];
    if (provider == TGOnegramTranslatorProviderDeepL || provider == TGOnegramTranslatorProviderLLM)
    {
        NSString *secretKey = provider == TGOnegramTranslatorProviderDeepL ? TGOnegramSecretTranslatorDeepLKey : TGOnegramSecretTranslatorLLMKey;
        bool hasKey = [TGOnegramSettings secretForKey:secretKey].length != 0;
        [items addObject:[self actionWithTitle:TGLocalized(@"OnegramSettings.TranslateKey") variant:hasKey ? TGLocalized(@"OnegramSettings.KeySet") : TGLocalized(@"OnegramSettings.KeyMissing") description:TGLocalized(@"OnegramSettings.TranslateKeyInfo") pressed:^
        {
            TGOnegramTranslatorSettingsController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            [strongSelf pushTextInputWithTitle:TGLocalized(@"OnegramSettings.TranslateKey") text:[TGOnegramSettings secretForKey:secretKey] placeholder:TGLocalized(@"OnegramSettings.TranslateKeyPlaceholder") secure:true footer:TGLocalized(provider == TGOnegramTranslatorProviderDeepL ? @"OnegramSettings.TranslateKeyDeepLInfo" : @"OnegramSettings.TranslateKeyLLMInfo") completion:^(NSString *text)
            {
                [TGOnegramSettings setSecret:text forKey:secretKey];
            }];
        }]];
    }
    if (provider == TGOnegramTranslatorProviderLLM)
    {
        [items addObject:[self actionWithTitle:TGLocalized(@"OnegramSettings.TranslateEndpoint") variant:[[NSURL URLWithString:[TGOnegramSettings stringForKey:TGOnegramSettingTranslatorLLMEndpoint]] host] ?: @"" description:TGLocalized(@"OnegramSettings.TranslateEndpointInfo") pressed:^
        {
            TGOnegramTranslatorSettingsController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            [strongSelf pushTextInputWithTitle:TGLocalized(@"OnegramSettings.TranslateEndpoint") text:[TGOnegramSettings stringForKey:TGOnegramSettingTranslatorLLMEndpoint] placeholder:@"https://api.openai.com/v1" secure:false footer:TGLocalized(@"OnegramSettings.TranslateEndpointInfo") completion:^(NSString *text)
            {
                if (text.length != 0)
                    [TGOnegramSettings setString:text forKey:TGOnegramSettingTranslatorLLMEndpoint];
            }];
        }]];
        [items addObject:[self actionWithTitle:TGLocalized(@"OnegramSettings.TranslateModel") variant:[TGOnegramSettings stringForKey:TGOnegramSettingTranslatorLLMModel] pressed:^
        {
            TGOnegramTranslatorSettingsController *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            [strongSelf pushTextInputWithTitle:TGLocalized(@"OnegramSettings.TranslateModel") text:[TGOnegramSettings stringForKey:TGOnegramSettingTranslatorLLMModel] placeholder:@"gpt-4o-mini" secure:false footer:nil completion:^(NSString *text)
            {
                if (text.length != 0)
                    [TGOnegramSettings setString:text forKey:TGOnegramSettingTranslatorLLMModel];
            }];
        }]];
    }

    return @[[self sectionWithHeader:nil items:items footer:nil]];
}

@end
