#import "TGGroupCallJoinResult.h"

#import "TGGroupCallInfo.h"

@interface TGGroupCallJoinResult ()

@property (nonatomic, strong) TGGroupCallInfo *info;
@property (nonatomic, strong) NSString *params;
@property (nonatomic) int32_t connectionMode;
@property (nonatomic) bool isExternalStream;

@end

@implementation TGGroupCallJoinResult

- (instancetype)initWithInfo:(TGGroupCallInfo *)info params:(NSString *)params connectionMode:(int32_t)connectionMode isExternalStream:(bool)isExternalStream
{
    self = [super init];
    if (self != nil)
    {
        _info = info;
        _params = params;
        _connectionMode = connectionMode;
        _isExternalStream = isExternalStream;
    }
    return self;
}

@end
