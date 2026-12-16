#import "TGGroupCallStreamPart.h"

@interface TGGroupCallStreamPart ()

@property (nonatomic) int64_t timestampMilliseconds;
@property (nonatomic) int32_t status;
@property (nonatomic, strong) NSData *data;

@end

@implementation TGGroupCallStreamPart

- (instancetype)initWithTimestamp:(int64_t)timestamp status:(int32_t)status data:(NSData *)data
{
    self = [super init];
    if (self != nil)
    {
        _timestampMilliseconds = timestamp;
        _status = status;
        _data = data;
    }
    return self;
}

@end
