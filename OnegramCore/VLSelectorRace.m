#import "VLSelectorRace.h"

@implementation VLSelectorRace

- (instancetype)initWithCount:(unsigned int)count {
    self = [super init];
    if (self) {
        condition = [[NSCondition alloc] init];
        results = [[NSMutableArray alloc] initWithCapacity:count];
        for (unsigned int i = 0; i < count; i++) {
            [results addObject:[NSNull null]];
        }
        winner = -1;
        winnerMs = -1;
    }
    return self;
}

- (void)dealloc {
    [condition release];
    [results release];
    [super dealloc];
}

@end
