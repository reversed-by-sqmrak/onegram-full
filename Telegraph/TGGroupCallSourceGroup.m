#import "TGGroupCallSourceGroup.h"

@interface TGGroupCallSourceGroup ()

@property (nonatomic, strong) NSString *semantics;
@property (nonatomic, strong) NSArray *sources;

@end

@implementation TGGroupCallSourceGroup

- (instancetype)initWithSemantics:(NSString *)semantics sources:(NSArray *)sources
{
    self = [super init];
    if (self != nil)
    {
        _semantics = semantics != nil ? semantics : @"";
        _sources = sources != nil ? sources : @[];
    }
    return self;
}

@end
