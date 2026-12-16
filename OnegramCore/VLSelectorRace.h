#import <Foundation/Foundation.h>

@interface VLSelectorRace : NSObject {
@public
    NSCondition *condition;
    NSMutableArray *results;
    int winner;
    int winnerMs;
    unsigned int running;
    unsigned int finished;
}

- (instancetype)initWithCount:(unsigned int)count;
- (void)dealloc;

@end
