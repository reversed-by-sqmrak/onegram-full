#import <Foundation/Foundation.h>

extern NSString * const VLESSLatencyDidChangeNotification;

@class VLLatencyState;

@interface VLESSLatency : NSObject

+ (VLESSLatency *)shared;

- (instancetype)init;
- (void)dealloc;
- (void)postChange;
- (VLLatencyState *)stateForLine:(NSString *)line;
- (void)updateLines:(NSArray *)lines checkedLines:(NSArray *)checkedLines;
- (void)work;
- (NSNumber *)latencyForLine:(NSString *)line;
- (NSString *)failureForLine:(NSString *)line;
- (BOOL)isTestingLine:(NSString *)line;

@end
