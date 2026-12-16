#import <Foundation/Foundation.h>

@class TGGroupCallInfo;
@class TGGroupCallParticipantsPage;

@interface TGGroupCallFullInfo : NSObject

@property (nonatomic, strong, readonly) TGGroupCallInfo *info;
@property (nonatomic, strong, readonly) TGGroupCallParticipantsPage *participants;

- (instancetype)initWithInfo:(TGGroupCallInfo *)info participants:(TGGroupCallParticipantsPage *)participants;

@end
