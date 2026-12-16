#import <Foundation/Foundation.h>

@class TGGroupCallInfo;

@interface TGGroupCallJoinResult : NSObject

@property (nonatomic, strong, readonly) TGGroupCallInfo *info;
@property (nonatomic, strong, readonly) NSString *params;
@property (nonatomic, readonly) int32_t connectionMode;
@property (nonatomic, readonly) bool isExternalStream;

- (instancetype)initWithInfo:(TGGroupCallInfo *)info params:(NSString *)params connectionMode:(int32_t)connectionMode isExternalStream:(bool)isExternalStream;

@end
