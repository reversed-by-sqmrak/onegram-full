#import <Foundation/Foundation.h>

@class VLESSConfig;

@interface VLLatencyState : NSObject {
@public
    VLESSConfig *config;
    BOOL unsupported;
    BOOL datagram;
    double pingedAt;
    int pingMs;
    struct { int values[5]; unsigned int count; unsigned int next; } pingSamples;
    int pingFailures;
    double checkedAt;
    int checkMs;
    struct { int values[5]; unsigned int count; unsigned int next; } checkSamples;
    int checkFailures;
    BOOL checked;
    NSString *failure;
}

- (void)dealloc;
- (void)forgetMeasurements;
- (BOOL)unavailable;
- (int)dueJobAt:(double)now allowCheck:(BOOL)allowCheck;

@end
