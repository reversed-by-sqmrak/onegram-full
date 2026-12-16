#import <Foundation/Foundation.h>

@interface TGGroupCallVideoChannelRequest : NSObject

@property (nonatomic, strong, readonly) NSString *endpointId;
@property (nonatomic, strong, readonly) NSArray *sourceGroups;
@property (nonatomic, readonly) int32_t minQuality;
@property (nonatomic, readonly) int32_t maxQuality;

- (instancetype)initWithEndpointId:(NSString *)endpointId sourceGroups:(NSArray *)sourceGroups minQuality:(int32_t)minQuality maxQuality:(int32_t)maxQuality;

@end
