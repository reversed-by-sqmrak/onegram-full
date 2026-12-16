#import "TGMessageReactionDigestContentProperty.h"

#import "../submodules/LegacyComponents/LegacyComponents/PSKeyValueCoder.h"

@implementation TGMessageReactionDigestContentProperty

- (instancetype)initWithSummaryText:(NSString *)summary selectedReaction:(NSString *)selectedReaction
{
    self = [super init];
    if (self != nil)
    {
        _summary = [summary copy];
        _chosenReaction = [selectedReaction copy];
    }
    return self;
}

- (instancetype)initWithKeyValueCoder:(PSKeyValueCoder *)coder
{
    return [self initWithSummaryText:[coder decodeStringForCKey:"rs"] selectedReaction:[coder decodeStringForCKey:"rc"]];
}

- (void)encodeWithKeyValueCoder:(PSKeyValueCoder *)coder
{
    [coder encodeString:_summary ?: @"" forCKey:"rs"];
    [coder encodeString:_chosenReaction ?: @"" forCKey:"rc"];
}

@end
