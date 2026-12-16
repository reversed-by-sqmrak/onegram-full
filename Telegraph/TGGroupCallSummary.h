#import <Foundation/Foundation.h>

@class TGGroupCallInfo;

@interface TGGroupCallSummary : NSObject

@property (nonatomic, readonly) int64_t peerId;
@property (nonatomic, strong, readonly) TGGroupCallInfo *info;
@property (nonatomic, strong, readonly) NSArray *topParticipantPeerIds;

- (instancetype)initWithPeerId:(int64_t)peerId info:(TGGroupCallInfo *)info topParticipantPeerIds:(NSArray *)topParticipantPeerIds;

@end
