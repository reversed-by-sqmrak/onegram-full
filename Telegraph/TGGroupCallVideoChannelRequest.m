#import "TGGroupCallVideoChannelRequest.h"

@interface TGGroupCallVideoChannelRequest ()

@property (nonatomic, strong) NSString *endpointId;
@property (nonatomic, strong) NSArray *sourceGroups;
@property (nonatomic) int32_t minQuality;
@property (nonatomic) int32_t maxQuality;

@end

@implementation TGGroupCallVideoChannelRequest

- (instancetype)initWithEndpointId:(NSString *)endpointId sourceGroups:(NSArray *)sourceGroups minQuality:(int32_t)minQuality maxQuality:(int32_t)maxQuality
{
    self = [super init];
    if (self != nil)
    {
        _endpointId = endpointId;
        _sourceGroups = sourceGroups;
        _minQuality = minQuality;
        _maxQuality = maxQuality;
    }
    return self;
}

@end
