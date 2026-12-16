#import <Foundation/Foundation.h>

@interface TGGroupCallStreamPart : NSObject

@property (nonatomic, readonly) int64_t timestampMilliseconds;
@property (nonatomic, readonly) int32_t status;
@property (nonatomic, strong, readonly) NSData *data;

- (instancetype)initWithTimestamp:(int64_t)timestamp status:(int32_t)status data:(NSData *)data;

@end
